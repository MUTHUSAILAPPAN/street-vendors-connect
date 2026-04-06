import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/services/map_search_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../providers/registration_flow_provider.dart';

class VendorProfileSetupScreen extends ConsumerStatefulWidget {
  const VendorProfileSetupScreen({super.key});

  @override
  ConsumerState<VendorProfileSetupScreen> createState() => _VendorProfileSetupScreenState();
}

class _VendorProfileSetupScreenState extends ConsumerState<VendorProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _descriptionController = TextEditingController(text: 'Fresh vegetables every morning');
  final _operatingAreaController = TextEditingController();
  final _operatingPincodeController = TextEditingController();
  final _streetController = TextEditingController();
  final _startTimeController = TextEditingController(text: '07:00 AM');
  final _endTimeController = TextEditingController(text: '12:00 PM');
  final _idProofController = TextEditingController();

  final _mapSearchService = MapSearchService();
  Timer? _areaDebounce;
  Timer? _streetDebounce;

  final Set<String> _selectedTypes = {'Vegetables'};
  final Set<String> _days = {'Mon', 'Tue', 'Wed', 'Thu', 'Fri'};
  final List<String> _selectedStreets = [];

  String _routeType = 'Fixed Streets';
  String _vehicleType = _vehicleOptions.first;
  bool _notifyResidents = true;
  String? _gender;
  bool _saving = false;
  bool _detectingLocation = false;

  String? _selectedOperatingArea;
  List<MapPlaceSuggestion> _areaSuggestions = [];
  List<MapPlaceSuggestion> _streetSuggestions = [];

  @override
  void initState() {
    super.initState();
    final draft = ref.read(registrationFlowProvider).vendorDraft;
    _businessNameController.text = (draft['businessName'] as String?) ?? '';
    _descriptionController.text =
        (draft['description'] as String?) ?? 'Fresh vegetables every morning';
    _operatingAreaController.text = (draft['operatingArea'] as String?) ?? '';
    _selectedOperatingArea = _operatingAreaController.text.trim().isEmpty
        ? null
        : _operatingAreaController.text.trim();
    _operatingPincodeController.text = (draft['operatingPincode'] as String?) ?? '';

    final streetsDraft = draft['visitingStreets'];
    if (streetsDraft is List) {
      _selectedStreets.addAll(streetsDraft.cast<String>());
    } else {
      final streetText = streetsDraft as String?;
      if ((streetText?.trim().isNotEmpty ?? false)) {
      _selectedStreets.addAll(
        streetText!
            .split(',')
            .map((street) => street.trim())
            .where((street) => street.isNotEmpty),
      );
      }
    }

    _startTimeController.text = (draft['startTime'] as String?) ?? '07:00 AM';
    _endTimeController.text = (draft['endTime'] as String?) ?? '12:00 PM';
    _idProofController.text = (draft['idProofUrl'] as String?) ?? '';
    _routeType = (draft['routeType'] as String?) ?? _routeType;
    _vehicleType = ((draft['vehicleType'] as String?)?.trim().isNotEmpty ?? false)
      ? (draft['vehicleType'] as String).trim()
      : _vehicleOptions.first;
    _notifyResidents = (draft['notifyResidents'] as bool?) ?? true;

    final draftTypes = (draft['vendorTypes'] as List?)?.cast<String>();
    if (draftTypes != null && draftTypes.isNotEmpty) {
      _selectedTypes
        ..clear()
        ..addAll(draftTypes);
    }

    final draftDays = (draft['daysAvailable'] as List?)?.cast<String>();
    if (draftDays != null && draftDays.isNotEmpty) {
      _days
        ..clear()
        ..addAll(draftDays);
    }
  }

  @override
  void dispose() {
    _areaDebounce?.cancel();
    _streetDebounce?.cancel();
    _businessNameController.dispose();
    _descriptionController.dispose();
    _operatingAreaController.dispose();
    _operatingPincodeController.dispose();
    _streetController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _idProofController.dispose();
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
        final areaContext = _operatingAreaController.text.trim();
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

  Future<void> _applyOperatingAreaSuggestion(MapPlaceSuggestion suggestion) async {
    final selectedArea = suggestion.area ?? suggestion.displayName.split(',').first.trim();
    setState(() {
      _operatingAreaController.text = selectedArea;
      _selectedOperatingArea = selectedArea;
      if ((suggestion.pincode ?? '').trim().isNotEmpty) {
        _operatingPincodeController.text = suggestion.pincode!.trim();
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
        setState(() => _operatingPincodeController.text = lookup!.pincode!.trim());
      }
    } catch (_) {
      // Keep manual area text if reverse lookup fails.
    }
  }

  Future<void> _addStreet() async {
    final value = _streetController.text.trim();
    if (value.isEmpty || _selectedStreets.contains(value)) {
      return;
    }

    setState(() {
      _selectedStreets.add(value);
      _streetController.clear();
      _streetSuggestions = [];
    });
  }

  Future<void> _applyStreetSuggestion(MapPlaceSuggestion suggestion) async {
    final selectedStreet = suggestion.streetName ?? suggestion.displayName.split(',').first.trim();
    setState(() {
      _streetController.text = selectedStreet;
      _streetSuggestions = [];
    });
    await _addStreet();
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
        _operatingAreaController.text =
            lookup.area ?? lookup.address?.split(',').first.trim() ?? 'Current location';
        _selectedOperatingArea = _operatingAreaController.text.trim();
        if ((lookup.pincode ?? '').trim().isNotEmpty) {
          _operatingPincodeController.text = lookup.pincode!.trim();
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

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Complete Your Vendor Profile'),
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
              validator: (value) => (value ?? '').trim().isEmpty ? 'Enter name' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: registration.mobile,
              decoration: const InputDecoration(labelText: 'Phone Number'),
              enabled: false,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              hint: const Text('Gender (optional)'),
              items: const [
                DropdownMenuItem(value: 'Male', child: Text('Male')),
                DropdownMenuItem(value: 'Female', child: Text('Female')),
                DropdownMenuItem(value: 'Other', child: Text('Other')),
              ],
              onChanged: (value) => setState(() => _gender = value),
            ),
            const SizedBox(height: 16),
            const Text('Vendor Type', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _vendorTypes.map((type) {
                final selected = _selectedTypes.contains(type);
                return FilterChip(
                  label: Text(type),
                  selected: selected,
                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        _selectedTypes.add(type);
                      } else {
                        _selectedTypes.remove(type);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _businessNameController,
              decoration: const InputDecoration(labelText: 'Business Name (optional)'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _descriptionController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _operatingAreaController,
                    decoration: const InputDecoration(
                      labelText: 'Primary Operating Area',
                      hintText: 'Peelamedu',
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty ? 'Enter area' : null,
                    onChanged: (value) {
                      final trimmed = value.trim();
                      if (_selectedOperatingArea != trimmed) {
                        _operatingPincodeController.clear();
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
                      onTap: () => _applyOperatingAreaSuggestion(suggestion),
                    );
                  },
                ),
              ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _operatingPincodeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Pincode',
                hintText: 'Auto-filled after selecting area',
              ),
              validator: (value) {
                final v = (value ?? '').trim();
                if (v.length < 6) {
                  return 'Enter valid pincode';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            const Text('Visiting Streets', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _streetController,
                    decoration: const InputDecoration(
                      labelText: 'Street Name',
                      hintText: 'Type and pick a street',
                    ),
                    onChanged: _searchStreetSuggestions,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _addStreet,
                  icon: const Icon(Icons.add),
                ),
              ],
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
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _selectedStreets
                  .map(
                    (street) => InputChip(
                      label: Text(street),
                      onDeleted: () => setState(() => _selectedStreets.remove(street)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _routeType,
              items: const [
                DropdownMenuItem(value: 'Fixed Streets', child: Text('Fixed Streets')),
                DropdownMenuItem(value: 'Dynamic / roaming', child: Text('Dynamic / roaming')),
              ],
              onChanged: (value) => setState(() => _routeType = value ?? _routeType),
              decoration: const InputDecoration(labelText: 'Route Type'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _vehicleType,
              items: _vehicleOptions
                  .map((vehicle) => DropdownMenuItem(value: vehicle, child: Text(vehicle)))
                  .toList(),
              onChanged: (value) => setState(() => _vehicleType = value ?? _vehicleType),
              decoration: const InputDecoration(labelText: 'Vehicle of Travel'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _startTimeController,
                    decoration: const InputDecoration(labelText: 'Start Time'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _endTimeController,
                    decoration: const InputDecoration(labelText: 'End Time'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text('Days Available', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _weekDays.map((day) {
                final selected = _days.contains(day);
                return FilterChip(
                  label: Text(day),
                  selected: selected,
                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        _days.add(day);
                      } else {
                        _days.remove(day);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              value: _notifyResidents,
              onChanged: (value) => setState(() => _notifyResidents = value),
              title: const Text('Notify residents when I arrive'),
            ),
            TextFormField(
              controller: _idProofController,
              decoration: const InputDecoration(labelText: 'ID Proof URL (optional)'),
            ),
            const SizedBox(height: 16),
            CustomButton(
              label: _saving ? 'Saving...' : 'Save & Go Live',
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

                      ref.read(registrationFlowProvider.notifier).updateVendorDraft({
                            'businessName': _businessNameController.text,
                            'description': _descriptionController.text,
                            'operatingArea': _operatingAreaController.text,
                            'operatingPincode': _operatingPincodeController.text,
                            'visitingStreets': _selectedStreets,
                            'routeType': _routeType,
                            'vehicleType': _vehicleType,
                            'startTime': _startTimeController.text,
                            'endTime': _endTimeController.text,
                            'daysAvailable': _days.toList(),
                            'notifyResidents': _notifyResidents,
                            'idProofUrl': _idProofController.text,
                            'vendorTypes': _selectedTypes.toList(),
                          });

                      await ref.read(userProfileServiceProvider).saveVendorProfileSetup(
                            uid: user.uid,
                            fullName: registration.fullName,
                            phone: registration.mobile,
                            businessName: _businessNameController.text,
                            description: _descriptionController.text,
                            vendorTypes: _selectedTypes.toList(),
                            operatingArea: _operatingAreaController.text,
                            operatingPincode: _operatingPincodeController.text,
                            visitingStreets: _selectedStreets,
                            routeType: _routeType,
                            vehicleType: _vehicleType,
                            startTime: _startTimeController.text,
                            endTime: _endTimeController.text,
                            daysAvailable: _days.toList(),
                            notifyResidents: _notifyResidents,
                            gender: _gender,
                            idProofUrl: _idProofController.text.trim().isEmpty
                                ? null
                                : _idProofController.text.trim(),
                          );

                      await ref.read(vendorServiceProvider).syncVendorProfileToDiscovery(
                            vendorUid: user.uid,
                            vendorId: user.uid,
                            vendorProfile: ref.read(registrationFlowProvider).vendorDraft,
                          );

                      if (!context.mounted) {
                        return;
                      }

                      setState(() => _saving = false);
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        AppRoutes.vendorDashboard,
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

const _vendorTypes = ['Vegetables', 'Fruits', 'Dairy', 'Street Food', 'Flowers', 'Others'];
const _vehicleOptions = ['Cycle Cart', 'Bike', 'Auto Cart', 'Van', 'Truck'];
const _weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
