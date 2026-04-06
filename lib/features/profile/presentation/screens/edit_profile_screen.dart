import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/services/map_search_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../home/presentation/providers/home_providers.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _photoController = TextEditingController();
  final _operatingAreaController = TextEditingController();
  final _operatingPincodeController = TextEditingController();
  final _streetController = TextEditingController();
  final _activityController = TextEditingController();
  final _menuNameController = TextEditingController();
  final _menuPriceController = TextEditingController();

  final _mapSearchService = MapSearchService();
  final _imagePicker = ImagePicker();
  Timer? _areaDebounce;
  Timer? _streetDebounce;

  bool _saving = false;
  bool _vendorBootstrapDone = false;
  bool _vehicleDefaultEnsured = false;

  String _status = 'Available';
  String _vehicleType = _vehicleOptions.first;
  String? _photoPreviewUrl;
  String? _selectedOperatingArea;
  final List<String> _servingStreets = [];
  final List<String> _currentActivities = [];
  final List<String> _menuItems = [];
  List<MapPlaceSuggestion> _areaSuggestions = [];
  List<MapPlaceSuggestion> _streetSuggestions = [];
  bool _detectingLocation = false;

  @override
  void dispose() {
    _areaDebounce?.cancel();
    _streetDebounce?.cancel();
    _nameController.dispose();
    _bioController.dispose();
    _photoController.dispose();
    _operatingAreaController.dispose();
    _operatingPincodeController.dispose();
    _streetController.dispose();
    _activityController.dispose();
    _menuNameController.dispose();
    _menuPriceController.dispose();
    super.dispose();
  }

  void _bootstrapVendorFields(UserModel profile) {
    if (_vendorBootstrapDone || profile.role != UserRole.vendor) {
      return;
    }

    final vendor = profile.vendorProfile ?? const <String, dynamic>{};
    _bioController.text = (vendor['bio'] as String?) ?? (vendor['description'] as String?) ?? '';
    _photoController.text = (vendor['profilePhotoUrl'] as String?) ?? '';
    _photoPreviewUrl = _photoController.text.trim().isEmpty ? null : _photoController.text;
    _operatingAreaController.text = (vendor['operatingArea'] as String?) ?? '';
    _selectedOperatingArea = _operatingAreaController.text.trim().isEmpty ? null : _operatingAreaController.text.trim();
    _operatingPincodeController.text = (vendor['operatingPincode'] as String?) ?? '';
    _status = (vendor['status'] as String?) ?? 'Available';
    _vehicleType = ((vendor['vehicleType'] as String?)?.trim().isNotEmpty ?? false)
      ? (vendor['vehicleType'] as String).trim()
      : _vehicleOptions.first;

    final streets = (vendor['visitingStreets'] as List?)?.cast<String>() ?? const <String>[];
    final activities = (vendor['currentActivities'] as List?)?.cast<String>() ?? const <String>[];
    final menu = (vendor['menuItems'] as List?)?.cast<String>() ?? const <String>[];

    _servingStreets
      ..clear()
      ..addAll(streets);
    _currentActivities
      ..clear()
      ..addAll(activities);
    _menuItems
      ..clear()
      ..addAll(menu);

    if (!_vehicleDefaultEnsured) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        ref.read(userProfileServiceProvider).ensureVendorVehicleDefault(
              uid: uid,
              existingVendorProfile: vendor,
            );
      }
      _vehicleDefaultEnsured = true;
    }

    _vendorBootstrapDone = true;
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final image = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        setState(() {
          _photoPreviewUrl = image.path;
          _photoController.text = image.path;
        });
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to pick image')),
      );
    }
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

  Future<void> _applyAreaSuggestion(MapPlaceSuggestion suggestion) async {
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
      // Keep manual area text if reverse lookup fails
    }
  }

  Future<void> _applyStreetSuggestion(MapPlaceSuggestion suggestion) async {
    final selectedStreet = suggestion.streetName ?? suggestion.displayName.split(',').first.trim();
    if (!_servingStreets.contains(selectedStreet)) {
      setState(() {
        _servingStreets.add(selectedStreet);
        _streetController.clear();
        _streetSuggestions = [];
      });
    }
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
        _operatingAreaController.text = lookup.area ?? lookup.address?.split(',').first.trim() ?? 'Current location';
        _selectedOperatingArea = _operatingAreaController.text.trim();
        if ((lookup.pincode ?? '').trim().isNotEmpty) {
          _operatingPincodeController.text = lookup.pincode!.trim();
        }
        if ((lookup.streetName ?? '').trim().isNotEmpty && !_servingStreets.contains(lookup.streetName)) {
          _servingStreets.add(lookup.streetName!.trim());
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
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Edit Profile'),
      ),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('No profile found.'));
          }

          if (_nameController.text.isEmpty && (profile.displayName?.isNotEmpty ?? false)) {
            _nameController.text = profile.displayName!;
          }

          _bootstrapVendorFields(profile);

          final completeness = _completeness(profile);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Profile completeness ${(completeness * 100).round()}%',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: LinearProgressIndicator(
                    value: completeness,
                    minHeight: 10,
                    backgroundColor: const Color(0xFF1D2230),
                    color: AppTheme.neonGreen,
                  ),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (value) => (value ?? '').trim().isEmpty ? 'Name required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: profile.phone,
                  enabled: false,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: profile.role.label,
                  enabled: false,
                  decoration: const InputDecoration(labelText: 'Current Role'),
                ),
                if (profile.role == UserRole.vendor) ...[
                  const SizedBox(height: 16),
                  const Text('Vendor Public Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bioController,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Bio'),
                  ),
                  const SizedBox(height: 14),
                  const Text('Profile Photo', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  if (_photoPreviewUrl != null && _photoPreviewUrl!.startsWith('http'))
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      height: 100,
                      width: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: DecorationImage(
                          image: NetworkImage(_photoPreviewUrl!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _pickImageFromGallery,
                    icon: const Icon(Icons.image_rounded),
                    label: const Text('Pick from Gallery'),
                  ),
                  if (_photoController.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Current: ${_photoController.text.split('/').last}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    items: _statusOptions
                        .map((status) => DropdownMenuItem(value: status, child: Text(status)))
                        .toList(),
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      setState(() => _status = value);
                    },
                    decoration: const InputDecoration(labelText: 'Status'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _vehicleType,
                    items: _vehicleOptions
                        .map((vehicle) => DropdownMenuItem(value: vehicle, child: Text(vehicle)))
                        .toList(),
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      setState(() => _vehicleType = value);
                    },
                    decoration: const InputDecoration(labelText: 'Vehicle of Travel'),
                  ),
                  const SizedBox(height: 14),
                  const Text('Operating Location', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _operatingAreaController,
                          decoration: const InputDecoration(
                            labelText: 'Place / Area',
                            hintText: 'Peelamedu',
                          ),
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
                          final areaLabel =
                              suggestion.area ?? suggestion.displayName.split(',').first.trim();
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
                  TextField(
                    controller: _operatingPincodeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Pincode',
                      hintText: 'Auto-filled after selecting place',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Serving Streets', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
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
                        onPressed: () {
                          final value = _streetController.text.trim();
                          if (value.isNotEmpty && !_servingStreets.contains(value)) {
                            setState(() {
                              _servingStreets.add(value);
                              _streetController.clear();
                              _streetSuggestions = [];
                            });
                          }
                        },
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
                          final streetLabel =
                              suggestion.streetName ?? suggestion.displayName.split(',').first.trim();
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
                    children: _servingStreets
                        .map(
                          (street) => InputChip(
                            label: Text(street),
                            onDeleted: () => setState(() => _servingStreets.remove(street)),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text('Current Activities', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _activityController,
                          decoration: const InputDecoration(
                            labelText: 'Add activity',
                            hintText: 'Fresh batch arrived',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () {
                          final value = _activityController.text.trim();
                          if (value.isNotEmpty) {
                            setState(() {
                              _currentActivities.add(value);
                              _activityController.clear();
                            });
                          }
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _currentActivities
                        .map(
                          (activity) => InputChip(
                            label: Text(activity),
                            onDeleted: () => setState(() => _currentActivities.remove(activity)),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text('Menu', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _menuNameController,
                          decoration: const InputDecoration(labelText: 'Item name'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _menuPriceController,
                          decoration: const InputDecoration(labelText: 'Price'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () {
                          final name = _menuNameController.text.trim();
                          final price = _menuPriceController.text.trim();
                          if (name.isNotEmpty && price.isNotEmpty) {
                            setState(() {
                              _menuItems.add('$name - $price');
                              _menuNameController.clear();
                              _menuPriceController.clear();
                            });
                          }
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _menuItems
                        .map(
                          (menu) => InputChip(
                            label: Text(menu),
                            onDeleted: () => setState(() => _menuItems.remove(menu)),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 16),
                CustomButton(
                  label: _saving ? 'Saving...' : 'Save Changes',
                  onPressed: _saving
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) {
                            return;
                          }

                          final uid = FirebaseAuth.instance.currentUser?.uid;
                          if (uid == null) {
                            return;
                          }

                          setState(() => _saving = true);

                          await ref.read(userProfileServiceProvider).updateDisplayName(
                                uid: uid,
                                displayName: _nameController.text,
                              );

                          if (profile.role == UserRole.vendor) {
                            await ref.read(userProfileServiceProvider).updateVendorPublicProfile(
                                  uid: uid,
                                  displayName: _nameController.text,
                                  bio: _bioController.text,
                                  profilePhotoUrl: _photoController.text,
                                  status: _status,
                                  vehicleType: _vehicleType,
                                  currentActivities: _currentActivities,
                                  menuItems: _menuItems,
                                );

                            await ref.read(userProfileServiceProvider).updateVendorVisitingStreets(
                                  uid: uid,
                                  visitingStreets: _servingStreets,
                                );

                            await ref.read(vendorServiceProvider).syncVendorProfileToDiscovery(
                                  vendorUid: uid,
                                  vendorId: uid,
                                  vendorProfile: profile.vendorProfile ?? const <String, dynamic>{},
                                );
                          }

                          if (!context.mounted) {
                            return;
                          }

                          setState(() => _saving = false);
                          Navigator.pop(context);
                        },
                ),
                const SizedBox(height: 10),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: const Color(0xFF171C25),
                  leading: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white70),
                  title: const Text('Request role change'),
                  subtitle: const Text(
                    'Role changes are restricted and require admin approval.',
                    style: TextStyle(color: Colors.white70),
                  ),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Role change request submitted for approval')),
                    );
                  },
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Error: $error')),
      ),
    );
  }

  double _completeness(UserModel profile) {
    var score = 0;
    const max = 5;

    if ((profile.displayName?.trim().isNotEmpty ?? false)) score++;
    if (profile.phone.trim().isNotEmpty) score++;
    if (profile.profileCompleted) score++;
    if (profile.role == UserRole.vendor && profile.vendorProfile != null) score++;
    if (profile.role == UserRole.resident && profile.residentProfile != null) score++;

    return score / max;
  }
}

const _statusOptions = [
  'Available',
  'Arriving Now',
  'On the Move',
  'Taking a Break',
  'Offline',
];

const _vehicleOptions = ['Cycle Cart', 'Bike', 'Auto Cart', 'Van', 'Truck'];
