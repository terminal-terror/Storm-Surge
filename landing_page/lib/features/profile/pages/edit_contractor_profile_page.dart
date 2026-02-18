import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../jobs/data/address_autocomplete_service.dart';

class EditContractorProfilePage extends StatefulWidget {
  const EditContractorProfilePage({super.key});

  @override
  State<EditContractorProfilePage> createState() =>
      _EditContractorProfilePageState();
}

class _EditContractorProfilePageState extends State<EditContractorProfilePage> {
  final supabase = Supabase.instance.client;
  final _picker = ImagePicker();

  /// Supabase Storage bucket for profile photos.
  /// Create this bucket in Supabase Storage and mark it PUBLIC:
  ///   profile-photos
  static const String _profilePhotosBucket = 'profile-photos';

  bool isLoading = true;
  bool isSaving = false;
  String? error;

  // --- Avatar state ---
  String? _avatarUrl; // existing (from DB)
  Uint8List? _avatarBytes; // new selection (not uploaded yet)

  // ---- Controllers (your file already had most of these) ----
  final companyNameController = TextEditingController();

  // Phone is stored in `profiles.phone` (NOT contractor_profiles)
  final phoneController = TextEditingController();

  // Stored as TEXT in contractor_profiles (comma-separated)
  final servicesController = TextEditingController();

  // Address and zip (zip separate)
  final addressController = TextEditingController();
  final zipCodeController = TextEditingController();

  // UI says miles. DB column should be service_radius_miles.
  final serviceRadiusMilesController = TextEditingController();

  // Stored as TEXT (comma-separated zip codes) in contractor_profiles.service_zip_codes
  final serviceZipCodesController = TextEditingController();

  // Contractor preference: willing to work outside normal zips during Storm Surge
  bool _stormSurgeOptIn = false;

  final licenseNumberController = TextEditingController();

  // Optional business url
  final businessUrlController = TextEditingController();

  // Address autocomplete selection
  double? _selectedLat;
  double? _selectedLng;

  @override
  void initState() {
    super.initState();
    _loadContractorProfile();
  }

  @override
  void dispose() {
    companyNameController.dispose();
    phoneController.dispose();
    servicesController.dispose();
    addressController.dispose();
    zipCodeController.dispose();
    serviceRadiusMilesController.dispose();
    serviceZipCodesController.dispose();
    // stormSurge bool no dispose
    licenseNumberController.dispose();
    businessUrlController.dispose();
    super.dispose();
  }

  String _onlyDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

  bool _looksLikePhone(String input) {
    final digits = _onlyDigits(input);
    // allow empty (optional), otherwise require 10+ digits
    return digits.isEmpty || digits.length >= 10;
  }

  Future<void> _loadContractorProfile() async {
    try {
      setState(() {
        isLoading = true;
        error = null;
      });

      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      // 1) Load phone from base profile
      final baseProfile = await supabase
          .from('profiles')
          .select('phone')
          .eq('id', user.id)
          .maybeSingle();

      phoneController.text = (baseProfile?['phone'] ?? '').toString();

      // 2) Load contractor profile row
      final contractor = await supabase
          .from('contractor_profiles')
          .select(
            'company_name, license_number, service_radius_miles, services, service_zip_codes, '
            'lat, lng, address, zip_code, business_url, avatar_url, storm_surge_opt_in',
          )
          .eq('contractor_id', user.id)
          .maybeSingle();

      if (contractor == null) {
        // Auto-create row so the user can save immediately.
        await supabase.from('contractor_profiles').upsert({
          'contractor_id': user.id,
        });

        setState(() => isLoading = false);
        return;
      }

      companyNameController.text = (contractor['company_name'] ?? '').toString();
      licenseNumberController.text =
          (contractor['license_number'] ?? '').toString();

      serviceRadiusMilesController.text =
          (contractor['service_radius_miles'] ?? '').toString();

      servicesController.text = (contractor['services'] ?? '').toString();
      serviceZipCodesController.text =
          (contractor['service_zip_codes'] ?? '').toString();

      addressController.text = (contractor['address'] ?? '').toString();
      zipCodeController.text = (contractor['zip_code'] ?? '').toString();

      _selectedLat = contractor['lat'] != null
          ? (contractor['lat'] as num).toDouble()
          : null;
      _selectedLng = contractor['lng'] != null
          ? (contractor['lng'] as num).toDouble()
          : null;

      businessUrlController.text = (contractor['business_url'] ?? '').toString();

      _stormSurgeOptIn = contractor['storm_surge_opt_in'] == true;

      _avatarUrl = (contractor['avatar_url'] ?? '').toString().trim();
      if (_avatarUrl != null && _avatarUrl!.isEmpty) _avatarUrl = null;

      setState(() => isLoading = false);
    } catch (e) {
      setState(() {
        error = e.toString();
        isLoading = false;
      });
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      setState(() {
        _avatarBytes = bytes;
      });
    } catch (e) {
      setState(() => error = 'Failed to pick image: $e');
    }
  }

  /// Uploads avatar and returns a URL to display.
  ///
  /// IMPORTANT:
  /// - If your bucket is PUBLIC, `getPublicUrl()` works and Image.network will load.
  /// - If your bucket is PRIVATE, Image.network will fail unless you use signed URLs.
  ///
  /// This file uses PUBLIC URLs (recommended for profile photos).
  Future<String> _uploadAvatarAndGetUrl({
    required String uid,
    required Uint8List bytes,
  }) async {
    // ✅ deterministic path; overwrites same file every time
    final filePath = 'contractor_profiles/$uid/avatar.jpg';

    await supabase.storage.from(_profilePhotosBucket).uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );

    final publicUrl =
        supabase.storage.from(_profilePhotosBucket).getPublicUrl(filePath);

    return publicUrl;
  }

  int? _parseIntOrNull(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    return int.tryParse(t);
  }

  bool _looksLikeUrl(String input) {
    final s = input.trim();
    if (s.isEmpty) return true;
    return s.startsWith('http://') || s.startsWith('https://');
  }

  Future<void> _save() async {
    try {
      setState(() {
        isSaving = true;
        error = null;
      });

      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('User not logged in');
      final uid = user.id;

      // ===============================
      // AVATAR UPLOAD + FORCE SAVE URL
      // ===============================
      if (_avatarBytes != null) {
        final avatarUrlToSave = await _uploadAvatarAndGetUrl(
          uid: uid,
          bytes: _avatarBytes!,
        );

        // Force-save to the exact row the profile page reads
        await supabase
            .from('contractor_profiles')
            .update({'avatar_url': avatarUrlToSave})
            .eq('contractor_id', uid);

        setState(() {
          _avatarUrl = avatarUrlToSave;
          _avatarBytes = null;
        });
      }

      // -------- Validations ----------
      final company = companyNameController.text.trim();
      if (company.isEmpty) {
        throw Exception('Company name is required.');
      }

      final phone = phoneController.text.trim();
      if (!_looksLikePhone(phone)) {
        throw Exception(
          'Please enter a valid phone number (10+ digits), or leave it blank.',
        );
      }

      final addr = addressController.text.trim();
      if (addr.isEmpty) throw Exception('Address is required.');

      final zip = zipCodeController.text.trim();
      if (zip.isEmpty) throw Exception('Zip code is required.');

      final radiusMiles = _parseIntOrNull(serviceRadiusMilesController.text);
      if (serviceRadiusMilesController.text.trim().isNotEmpty &&
          radiusMiles == null) {
        throw Exception('Service radius must be a whole number (miles).');
      }

      final url = businessUrlController.text.trim();
      if (!_looksLikeUrl(url)) {
        throw Exception('Business URL must start with https:// (or leave blank).');
      }

      // ✅ Ensure we have coordinates even if they typed/pasted and never selected a suggestion
      double? lat = _selectedLat;
      double? lng = _selectedLng;

      if (lat == null || lng == null) {
        final coords =
            await AddressAutocompleteService.fetchLatLngForAddress(addr);
        lat = coords?.latitude;
        lng = coords?.longitude;
      }

      if (lat == null || lng == null) {
        throw Exception(
          'Could not determine coordinates for that address. Please select a suggestion from the dropdown.',
        );
      }

      // If a new avatar was picked, upload it now and store URL
      String? avatarUrlToSave = _avatarUrl;
      if (_avatarBytes != null) {
        avatarUrlToSave =
            await _uploadAvatarAndGetUrl(uid: uid, bytes: _avatarBytes!);
      }

      // 1) Save phone to `profiles`
      await supabase.from('profiles').update({
        'phone': phone.isEmpty ? null : phone,
      }).eq('id', uid);

      // 2) Save contractor fields to `contractor_profiles`
      await supabase.from('contractor_profiles').upsert({
        'contractor_id': uid,
        'company_name': company,
        'services': servicesController.text.trim().isEmpty
            ? null
            : servicesController.text.trim(),
        'address': addr,
        'zip_code': zip,
        'service_radius_miles': radiusMiles,
        'service_zip_codes': serviceZipCodesController.text.trim().isEmpty
            ? null
            : serviceZipCodesController.text.trim(),
        'storm_surge_opt_in': _stormSurgeOptIn,
        'license_number': licenseNumberController.text.trim().isEmpty
            ? null
            : licenseNumberController.text.trim(),
        'business_url': url.isEmpty ? null : url,
        'lat': lat,
        'lng': lng,
        'avatar_url': avatarUrlToSave,
      });

      if (!mounted) return;

      setState(() {
        _avatarUrl = avatarUrlToSave;
        _avatarBytes = null;
        _selectedLat = lat;
        _selectedLng = lng;
      });

      Navigator.pop(context, true);
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => isSaving = false);
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade800,
          ),
        ),
      );

  InputDecoration _inputDeco(String hint, {IconData? icon}) => InputDecoration(
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon),
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.blue.shade600, width: 1.6),
        ),
      );

  Widget _avatarCircle() {
    // Preview newly picked bytes first
    if (_avatarBytes != null) {
      return CircleAvatar(
        radius: 32,
        backgroundColor: Colors.grey.shade300,
        backgroundImage: MemoryImage(_avatarBytes!),
      );
    }

    final hasExistingAvatar =
        (_avatarUrl != null && _avatarUrl!.trim().isNotEmpty);

    if (!hasExistingAvatar) {
      return CircleAvatar(
        radius: 32,
        backgroundColor: Colors.grey.shade300,
        child: const Icon(Icons.person, size: 34),
      );
    }

    return ClipOval(
      child: SizedBox(
        width: 64,
        height: 64,
        child: Image.network(
          _avatarUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, err, stack) {
            return Container(
              color: Colors.grey.shade300,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image, size: 28),
            );
          },
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Container(
              color: Colors.grey.shade200,
              alignment: Alignment.center,
              child: const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Contractor Profile')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _loadContractorProfile,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Contractor Profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Top card: avatar + company name
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _avatarCircle(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          companyNameController.text.trim().isEmpty
                              ? 'Your Company'
                              : companyNameController.text.trim(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap to update your profile photo',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: isSaving ? null : _pickAvatar,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Photo'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Form card (REORDERED to your requested order)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1) Company name
                  _label('Company name'),
                  TextField(
                    controller: companyNameController,
                    decoration: _inputDeco(
                      'e.g. Storm Surge Roofing',
                      icon: Icons.business,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),

                  // 2) Phone number
                  _label('Phone number'),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: _inputDeco(
                      'e.g. (618) 555-1234',
                      icon: Icons.phone,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3) Services offered
                  _label('Services offered (comma-separated)'),
                  TextField(
                    controller: servicesController,
                    decoration: _inputDeco(
                      'e.g. Roofing, Plumbing, Drywall',
                      icon: Icons.build,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4) Address (autocomplete)
                  _label('Address'),
                  TypeAheadField<AddressSuggestion>(
                    controller: addressController,
                    suggestionsCallback: (search) async {
                      if (search.trim().length < 3) {
                        return const <AddressSuggestion>[];
                      }
                      return AddressAutocompleteService.fetchSuggestions(search);
                    },
                    itemBuilder: (context, suggestion) => ListTile(
                      title: Text(suggestion.description),
                    ),
                    onSelected: (suggestion) async {
                      addressController.text = suggestion.description;

                      final coords = await AddressAutocompleteService
                          .fetchLatLngFromPlaceId(suggestion.placeId);

                      if (!mounted) return;
                      setState(() {
                        _selectedLat = coords?.latitude;
                        _selectedLng = coords?.longitude;
                      });
                    },
                    builder: (context, controller, focusNode) {
                      return TextField(
                        controller: controller,
                        focusNode: focusNode,
                        decoration: _inputDeco(
                          'Start typing your address...',
                          icon: Icons.location_on,
                        ),
                        onChanged: (_) {
                          // user edited text => coords no longer trustworthy
                          setState(() {
                            _selectedLat = null;
                            _selectedLng = null;
                          });
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // 5) Zip Code (separate)
                  _label('Zip code'),
                  TextField(
                    controller: zipCodeController,
                    keyboardType: TextInputType.number,
                    decoration: _inputDeco('e.g. 62221', icon: Icons.pin_drop),
                  ),
                  const SizedBox(height: 14),

                  // 6) Service Radius
                  _label('Service radius (miles)'),
                  TextField(
                    controller: serviceRadiusMilesController,
                    keyboardType: TextInputType.number,
                    decoration: _inputDeco('e.g. 25', icon: Icons.my_location),
                  ),
                  const SizedBox(height: 14),

                  // 7) Accepted zip codes (list)
                  _label('Accepted zip codes (comma-separated)'),
                  TextField(
                    controller: serviceZipCodesController,
                    decoration: _inputDeco(
                      'e.g. 62221, 62226, 62269',
                      icon: Icons.map,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 8) Storm surge toggle
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _stormSurgeOptIn,
                    onChanged: (v) => setState(() => _stormSurgeOptIn = v),
                    title: const Text(
                      'Storm Surge availability',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'If enabled, Storm Surge jobs may appear outside your accepted zip list (within your extended radius).',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                    secondary: const Icon(Icons.warning_amber),
                  ),
                  const SizedBox(height: 14),

                  // 9) License number
                  _label('License number (optional)'),
                  TextField(
                    controller: licenseNumberController,
                    decoration: _inputDeco('e.g. IL-123456', icon: Icons.badge),
                  ),
                  const SizedBox(height: 14),

                  // 10) Business URL
                  _label('Business URL (optional)'),
                  TextField(
                    controller: businessUrlController,
                    keyboardType: TextInputType.url,
                    decoration: _inputDeco(
                      'https://yourwebsite.com',
                      icon: Icons.public,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Save Profile',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ),

            const SizedBox(height: 8),

            if (_avatarUrl != null && _avatarUrl!.trim().isNotEmpty)
              Text(
                'Avatar URL saved.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
