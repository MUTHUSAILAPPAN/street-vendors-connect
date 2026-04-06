import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/services/map_search_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../providers/registration_flow_provider.dart';

class ResidentProfileSetupScreen extends ConsumerStatefulWidget {
  const ResidentProfileSetupScreen({super.key});

  @override
  ConsumerState<ResidentProfileSetupScreen> createState() => _ResidentProfileSetupScreenState();
}

class _ResidentProfileSetupScreenState extends ConsumerState<ResidentProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _streetController = TextEditingController();
  final _areaController = TextEditingController();
  final _landmarkController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _searchVendorController = TextEditingController();

  final _mapSearchService = MapSearchService();
  Timer? _areaDebounce;
  Timer? _streetDebounce;

  final Set<String> _preferredCategories = {'Vegetables', 'Fruits'};
  bool _notifyStreet = true;
  bool _notifyFavorite = true;
  bool _notifyNewVendor = true;
  bool _saving = false;
  bool _detectingLocation = false;

  String? _selectedAreaText;
  List<MapPlaceSuggestion> _areaSuggestions = [];
  List<MapPlaceSuggestion> _streetSuggestions = [];

  @override
  void initState() {
    super.initState();
    final draft = ref.read(registrationFlowProvider).residentDraft;
    _streetController.text = (draft['streetName'] as String?) ?? '';
    _areaController.text = (draft['area'] as String?) ?? '';
    _selectedAreaText = _areaController.text.trim().isEmpty ? null : _areaController.text.trim();
    _landmarkController.text = (draft['landmark'] as String?) ?? '';
    _pincodeController.text = (draft['pincode'] as String?) ?? '';
    _notifyStreet = (draft['notifyStreet'] as bool?) ?? true;
    _notifyFavorite = (draft['notifyFavoriteVendor'] as bool?) ?? true;
    _notifyNewVendor = (draft['notifyNewVendor'] as bool?) ?? true;

    final categories = (draft['preferredCategories'] as List?)?.cast<String>();
    if (categories != null && categories.isNotEmpty) {
      _preferredCategories
        ..clear()
        ..addAll(categories);
    }
  }

  @override
  void dispose() {
    _areaDebounce?.cancel();
    _streetDebounce?.cancel();
    _streetController.dispose();
    _areaController.dispose();
    _landmarkController.dispose();
    _pincodeController.dispose();
    _searchVendorController.dispose();
    super.dispose();
  }

  void _searchAreaSuggestions(String query) {
    _areaDebounce?.cancel();
    final trimmed = query.trim();

    if (trimmed.length < 2) {
      setState(() => _areaSuggestions = []);
      return;
    }

    _areaDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final results = await _mapSearchService.searchPlaces(trimmed);
        if (!mounted) {
          return;
        }
        setState(() => _areaSuggestions = results);
      } catch (_) {
        if (!mounted) {
          return;
        }
        setState(() => _areaSuggestions = []);
      }
    });
  }

  void _searchStreetSuggestions(String query) {
    _streetDebounce?.cancel();
    final trimmed = query.trim();

    if (trimmed.length < 2) {
      setState(() => _streetSuggestions = []);
      return;
    }

    _streetDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final areaContext = _areaController.text.trim();
        final searchQuery = areaContext.isEmpty ? trimmed : '$trimmed, $areaContext';
        final results = await _mapSearchService.searchPlaces(searchQuery);
        if (!mounted) {
          return;
        }
        setState(() {
          _streetSuggestions = results.where((result) => result.isStreet).toList();
        });
      } catch (_) {
        if (!mounted) {
          return;
        }
        setState(() => _streetSuggestions = []);
      }
    });
  }

  Future<void> _applyAreaSuggestion(MapPlaceSuggestion suggestion) async {
    final selectedArea = suggestion.area ?? suggestion.displayName.split(',').first.trim();
    setState(() {
      _areaController.text = selectedArea;
      _selectedAreaText = selectedArea;
      if ((suggestion.pincode ?? '').trim().isNotEmpty) {
        _pincodeController.text = suggestion.pincode!.trim();
      }
      _areaSuggestions = [];
      _streetSuggestions = [];
    });

    if (_streetController.text.trim().isNotEmpty) {
      _searchStreetSuggestions(_streetController.text);
    }

    if ((suggestion.pincode ?? '').trim().isNotEmpty) {
      return;
    }

    try {
      final lookup = await _mapSearchService.reverseLookup(suggestion.point);
      if (!mounted) {
        return;
      }
      if ((lookup?.pincode ?? '').trim().isNotEmpty) {
        setState(() => _pincodeController.text = lookup!.pincode!.trim());
      }
    } catch (_) {
      // Keep the manually typed area if reverse lookup fails.
    }
  }

  Future<void> _applyStreetSuggestion(MapPlaceSuggestion suggestion) async {
    final selectedStreet = suggestion.streetName ?? suggestion.displayName.split(',').first.trim();
    setState(() {
      _streetController.text = selectedStreet;
      _streetSuggestions = [];
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _detectingLocation = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage('Turn on location services to use this feature.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        _showMessage('Location permission is required to fetch your location.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final lookup = await _mapSearchService.reverseLookup(
        LatLng(position.latitude, position.longitude),
      );

      if (!mounted || lookup == null) {
        return;
      }

      setState(() {
        _areaController.text = lookup.area ?? lookup.address?.split(',').first.trim() ?? 'Current location';
        _selectedAreaText = _areaController.text.trim();
        if ((lookup.pincode ?? '').trim().isNotEmpty) {
          _pincodeController.text = lookup.pincode!.trim();
        }
        if ((lookup.streetName ?? '').trim().isNotEmpty) {
          _streetController.text = lookup.streetName!.trim();
        }
        _areaSuggestions = [];
        _streetSuggestions = [];
      });
    } catch (_) {
      _showMessage('Could not fetch your location right now.');
    } finally {
      if (mounted) {
        setState(() => _detectingLocation = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final registration = ref.watch(registrationFlowProvider);
    final vendors = ref.watch(filteredVendorsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Set Up Your Resident Profile'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _stepProgress('Step 3/3'),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: registration.fullName,
              decoration: const InputDecoration(labelText: 'Full Name'),
              validator: (value) => (value ?? '').trim().isEmpty ? 'Enter full name' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: registration.mobile,
              decoration: const InputDecoration(labelText: 'Phone Number'),
              enabled: false,
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _areaController,
                    decoration: const InputDecoration(
                      labelText: 'Place / Area',
                      hintText: 'Peelamedu',
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty ? 'Area is required' : null,
                    onChanged: (value) {
                      final trimmed = value.trim();
                      if (_selectedAreaText != trimmed) {
                        _pincodeController.clear();
                      }
                      _searchAreaSuggestions(value);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _detectingLocation ? null : _useCurrentLocation,
                  icon: _detectingLocation
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded),
                  tooltip: 'Use my location',
                ),
              ],
            ),
            if (_areaSuggestions.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(maxHeight: 180),
                decoration: BoxDecoration(
                  color: const Color(0xFF141A25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListView.builder(
                  itemCount: _areaSuggestions.length,
                  itemBuilder: (context, index) {
                    final suggestion = _areaSuggestions[index];
                    final areaLabel = suggestion.area ?? suggestion.displayName.split(',').first.trim();
                    final subtitleParts = <String>[
                      if ((suggestion.pincode ?? '').trim().isNotEmpty) suggestion.pincode!.trim(),
                      if ((suggestion.city ?? '').trim().isNotEmpty) suggestion.city!.trim(),
                    ];

                    return ListTile(
                      dense: true,
                      title: Text(areaLabel),
                      subtitle: Text(
                        subtitleParts.isEmpty ? suggestion.displayName : subtitleParts.join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => _applyAreaSuggestion(suggestion),
                    );
                  },
                ),
              ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _pincodeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Pincode',
                hintText: 'Auto-filled after selecting place',
              ),
              validator: (value) {
                final v = (value ?? '').trim();
                if (v.length < 6) {
                  return 'Enter valid pincode';
                }
                return null;
              },
              onChanged: (value) {
                final trimmed = value.trim();
                if (trimmed.isNotEmpty && trimmed != _pincodeController.text.trim()) {
                  return;
                }
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _streetController,
              decoration: const InputDecoration(
                labelText: 'Street Name',
                hintText: 'Ganapathy Road',
              ),
              validator: (value) => (value ?? '').trim().isEmpty ? 'Street is required' : null,
              onChanged: _searchStreetSuggestions,
            ),
            if (_streetSuggestions.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(maxHeight: 220),
                decoration: BoxDecoration(
                  color: const Color(0xFF141A25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListView.builder(
                  itemCount: _streetSuggestions.length,
                  itemBuilder: (context, index) {
                    final suggestion = _streetSuggestions[index];
                    final streetLabel = suggestion.streetName ?? suggestion.displayName.split(',').first.trim();
                    return ListTile(
                      dense: true,
                      title: Text(streetLabel),
                      subtitle: Text(
                        suggestion.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => _applyStreetSuggestion(suggestion),
                    );
                  },
                ),
              ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _landmarkController,
              decoration: const InputDecoration(labelText: 'Landmark (optional)'),
            ),
            const SizedBox(height: 14),
            const Text('Vendor Preferences', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _residentCategories.map((item) {
                final selected = _preferredCategories.contains(item);
                return FilterChip(
                  label: Text(item),
                  selected: selected,
                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        _preferredCategories.add(item);
                      } else {
                        _preferredCategories.remove(item);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            const Text('Suggested Vendors', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: _searchVendorController,
              decoration: const InputDecoration(labelText: 'Search vendors manually'),
            ),
            const SizedBox(height: 8),
            ...vendors.take(4).map(
                  (vendor) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171C25),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(vendor.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        TextButton(onPressed: () {}, child: const Text('Follow')),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              value: _notifyStreet,
              onChanged: (value) => setState(() => _notifyStreet = value),
              title: const Text('Notify when vendor enters my street'),
            ),
            SwitchListTile.adaptive(
              value: _notifyFavorite,
              onChanged: (value) => setState(() => _notifyFavorite = value),
              title: const Text('Notify when favorite vendor is nearby'),
            ),
            SwitchListTile.adaptive(
              value: _notifyNewVendor,
              onChanged: (value) => setState(() => _notifyNewVendor = value),
              title: const Text('Notify when new vendor is added'),
            ),
            const SizedBox(height: 12),
            CustomButton(
              label: _saving ? 'Saving...' : 'Finish Setup',
              onPressed: _saving
                  ? null
                  : () async {
                      if (!_formKey.currentState!.validate()) {
                        return;
                      }

                      final user = FirebaseAuth.instance.currentUser;
                      if (user == null) {
                        return;
                      }

                      setState(() => _saving = true);

                      ref.read(registrationFlowProvider.notifier).updateResidentDraft({
                            'streetName': _streetController.text,
                            'area': _areaController.text,
                            'landmark': _landmarkController.text,
                            'pincode': _pincodeController.text,
                            'preferredCategories': _preferredCategories.toList(),
                            'notifyStreet': _notifyStreet,
                            'notifyFavoriteVendor': _notifyFavorite,
                            'notifyNewVendor': _notifyNewVendor,
                          });

                      await ref.read(userProfileServiceProvider).saveResidentProfileSetup(
                            uid: user.uid,
                            fullName: registration.fullName,
                            phone: registration.mobile,
                            streetName: _streetController.text,
                            area: _areaController.text,
                            pincode: _pincodeController.text,
                            landmark: _landmarkController.text,
                            preferredCategories: _preferredCategories.toList(),
                            notifyStreet: _notifyStreet,
                            notifyFavoriteVendor: _notifyFavorite,
                            notifyNewVendor: _notifyNewVendor,
                          );

                      if (!context.mounted) {
                        return;
                      }

                      setState(() => _saving = false);
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        AppRoutes.home,
                        (route) => false,
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepProgress(String text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(
            value: 1,
            minHeight: 10,
            backgroundColor: const Color(0xFF1D2230),
            color: AppTheme.neonGreen,
          ),
        ),
      ],
    );
  }
}

const _residentCategories = ['Vegetables', 'Fruits', 'Dairy', 'Snacks', 'Others'];
