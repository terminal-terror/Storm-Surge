import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

import 'package:flutter_application_1/features/jobs/data/address_autocomplete_service.dart';

class JobRequestFormPage extends StatefulWidget {
  final VoidCallback? onBack;
  final bool showHeader;

  const JobRequestFormPage({
    super.key,
    this.onBack,
    this.showHeader = true,
  });

  @override
  State<JobRequestFormPage> createState() => _JobRequestFormPageState();
}

class _JobRequestFormPageState extends State<JobRequestFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _detailsController = TextEditingController();
  final _addressController = TextEditingController();

  // ✅ Zip code field (reliable source of zip)
  final _zipController = TextEditingController();

  // Optional apartment / unit number (Apt 2B, Unit 301, Suite 12, etc.)
  final _unitController = TextEditingController();

  final _accessNotesController = TextEditingController();
  final _budgetController = TextEditingController();
  final _picker = ImagePicker();

  String _category = 'General Repair';
  String _severity = 'Medium';
  bool _stormSurge = false;

  // Property type (House / Apartment / Commercial)
  String _propertyType = 'House';
  final List<String> _propertyTypes = const [
    'House',
    'Apartment',
    'Commercial Building',
  ];

  DateTime? _deadline;
  bool _isSubmitting = false;

  final List<Uint8List> _images = [];

  double? _selectedLat;
  double? _selectedLng;

  // ✅ Saved properties dropdown state
  List<Map<String, dynamic>> _properties = [];
  String? _selectedPropertyId;
  bool _loadingProperties = true;
  String? _propertiesError;

  @override
  void initState() {
    super.initState();
    _loadProperties();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    _addressController.dispose();
    _zipController.dispose();
    _unitController.dispose();
    _accessNotesController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _loadProperties() async {
    setState(() {
      _loadingProperties = true;
      _propertiesError = null;
    });

    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;

      if (userId == null) {
        setState(() {
          _properties = [];
          _loadingProperties = false;
          _propertiesError = 'You must be logged in.';
        });
        return;
      }

      
      final rows = await supabase
          .from('properties')
          .select('id, name, address, unit, lat, lng, created_at')
          .eq('homeowner_id', userId)
          .order('created_at', ascending: false);

      setState(() {
        _properties = List<Map<String, dynamic>>.from(rows);
        _loadingProperties = false;
      });
    } catch (e) {
      setState(() {
        _properties = [];
        _loadingProperties = false;
        _propertiesError = e.toString();
      });
    }
  }

  void _applySelectedProperty(String? propertyId) {
    if (propertyId == null) {
      setState(() => _selectedPropertyId = null);
      return;
    }

    final selected =
        _properties.firstWhere((p) => p['id'].toString() == propertyId);

    final address = (selected['address'] ?? '').toString();
    final unit = (selected['unit'] ?? '').toString().trim();

    final latVal = selected['lat'];
    final lngVal = selected['lng'];

    setState(() {
      _selectedPropertyId = propertyId;

      // Fill address/unit fields
      _addressController.text = address;
      _unitController.text = unit;

      // Fill coordinates (if present)
      _selectedLat = (latVal is num) ? latVal.toDouble() : null;
      _selectedLng = (lngVal is num) ? lngVal.toDouble() : null;
    });
  }

  Widget _buildPropertyDropdown() {
    // Loading state
    if (_loadingProperties) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 14),
        child: LinearProgressIndicator(),
      );
    }

    // Error state
    if (_propertiesError != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          'Could not load saved properties: $_propertiesError',
          style: const TextStyle(color: Colors.red),
        ),
      );
    }

    // Empty state (not an error)
    if (_properties.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 14),
        child: Text('No saved properties yet.'),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        value: _selectedPropertyId,
        decoration: const InputDecoration(
          labelText: 'Select Property',
          border: OutlineInputBorder(),
        ),
        items: _properties.map((p) {
          final id = p['id'].toString();
          final name = (p['name'] ?? 'Property').toString();
          final address = (p['address'] ?? '').toString();
          final unit = (p['unit'] ?? '').toString().trim();
          final subtitle = unit.isEmpty ? address : '$address • $unit';

          return DropdownMenuItem<String>(
            value: id,
            child: Text('$name — $subtitle'),
          );
        }).toList(),
        onChanged: _applySelectedProperty,
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (!mounted) return;
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _pickImages() async {
    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (!mounted) return;
    if (picked.isEmpty) return;

    final bytes = <Uint8List>[];
    for (final x in picked) {
      bytes.add(await x.readAsBytes());
    }
    if (!mounted) return;

    setState(() => _images.addAll(bytes));
  }

  void _removeImage(int index) {
    setState(() => _images.removeAt(index));
  }

  void _safeNavigateBack() {
    // Prefer the provided callback (works great for embedded layouts / web shells)
    if (widget.onBack != null) {
      widget.onBack!.call();
      return;
    }

    // If we were pushed normally, pop.
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }

    // Otherwise do nothing (prevents "blank page" / exception on web)
  }

  String? _validateZip(String? v) {
    final zip = (v ?? '').trim();
    if (zip.isEmpty) return 'Zip code required';
    if (!RegExp(r'^\d{5}$').hasMatch(zip)) return 'Enter a 5-digit zip';
    return null;
  }

  Future<void> _submit() async {
    debugPrint('SUBMIT pressed');

    if (_isSubmitting) {
      debugPrint('Already submitting — ignoring press');
      return;
    }

    // Force validators to show messages
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fix the highlighted fields.')),
      );
      debugPrint('Form validation failed');
      return;
    }

    final title = _titleController.text.trim();
    final details = _detailsController.text.trim();
    final address = _addressController.text.trim();
    final unitRaw = _unitController.text.trim();
    final accessNotes = _accessNotesController.text.trim();
    final zipFromField = _zipController.text.trim();

    // If address was typed/pasted (not selected), coords may still be null:
    if (_selectedLat == null || _selectedLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an address from the suggestions.'),
        ),
      );
      debugPrint('No coordinates selected for address');
      return;
    }

    if (_deadline == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a deadline')),
      );
      debugPrint('No deadline selected');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;

      if (userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You must be logged in')),
        );
        debugPrint('No userId');
        return;
      }

      // Optional: if user forgot to type zip, try extracting 5 digits from address text.
      // (But your suggestions don’t include zip, so this is just a safety net.)
      final zipMatch = RegExp(r'\b\d{5}\b').firstMatch(address);
      final zip = zipFromField.isNotEmpty ? zipFromField : zipMatch?.group(0);

      if (zip == null || !_validateZip(zip).isNullOrEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid 5-digit zip code.')),
        );
        debugPrint('Invalid zip computed: $zip');
        return;
      }

      final deadlineText =
          '${_deadline!.year.toString().padLeft(4, '0')}-'
          '${_deadline!.month.toString().padLeft(2, '0')}-'
          '${_deadline!.day.toString().padLeft(2, '0')}';

      final payload = {
        'homeowner_id': userId,
        'title': title,
        'description': details,
        'damage_type': _category,
        'urgency': _severity,

        // Keep address snapshot on job
        'address': address,

        // ✅ save into repair_requests.zip
        'zip': zip,

        // Optional unit / apartment / suite (Apt 2B, Unit 301, Suite 12, etc.)
        'unit': unitRaw.isEmpty ? null : unitRaw,

        'access_notes': accessNotes.isEmpty ? null : accessNotes,

        // Property type (House / Apartment / Commercial Building)
        'property_type': _propertyType,

        // Save coords
        'latitude': _selectedLat,
        'longitude': _selectedLng,

        // Optional: link to selected property if you have a property_id column
        'property_id': _selectedPropertyId,

        'deadline': deadlineText,
        'status': 'open',
        'storm_surge': _stormSurge,
        'priority_category': _stormSurge ? 'disaster' : null,
        'hazards': <String>[],
        'permissions': <String>[],
      };

      debugPrint('Inserting payload: $payload');

      // Insert the job request and get its new id back.
      final inserted = await supabase
          .from('repair_requests')
          .insert(payload)
          .select('id')
          .single();

      final jobId = inserted['id'].toString();

      // If the user attached photos, upload them to Storage and save their URLs.
      if (_images.isNotEmpty) {
        final bucket = 'job-photos';
        final uploadedUrls = <String>[];

        for (var i = 0; i < _images.length; i++) {
          final bytes = _images[i];
          final ts = DateTime.now().millisecondsSinceEpoch;
          final path = '$userId/$jobId/${ts}_$i.jpg';

          await supabase.storage.from(bucket).uploadBinary(
                path,
                bytes,
                fileOptions: const FileOptions(
                  upsert: true,
                  contentType: 'image/jpeg',
                ),
              );

          final publicUrl = supabase.storage.from(bucket).getPublicUrl(path);
          uploadedUrls.add(publicUrl);
        }

        await supabase
            .from('repair_requests')
            .update({'photo_urls': uploadedUrls})
            .eq('id', jobId);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request submitted')),
      );

      _safeNavigateBack();
    } catch (e, st) {
      debugPrint('Submit failed: $e');
      debugPrintStack(stackTrace: st);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Submit failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deadlineLabel = _deadline == null
        ? 'Select deadline'
        : '${_deadline!.month}/${_deadline!.day}/${_deadline!.year}';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showHeader) ...[
            Row(
              children: [
                if (widget.onBack != null)
                  IconButton(
                    tooltip: 'Back',
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
                Text(
                  'Request Service',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 14),

                DropdownButtonFormField<String>(
                  initialValue: _category,
                  items: const [
                    DropdownMenuItem(
                        value: 'General Repair', child: Text('General Repair')),
                    DropdownMenuItem(value: 'Plumbing', child: Text('Plumbing')),
                    DropdownMenuItem(
                        value: 'Electrical', child: Text('Electrical')),
                    DropdownMenuItem(value: 'HVAC', child: Text('HVAC')),
                    DropdownMenuItem(value: 'Roofing', child: Text('Roofing')),
                    // Add more categories here if you want
                  ],
                  onChanged: (v) => setState(() => _category = v ?? _category),
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                DropdownButtonFormField<String>(
                  initialValue: _severity,
                  items: const [
                    DropdownMenuItem(value: 'Low', child: Text('Low')),
                    DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'High', child: Text('High')),
                  ],
                  onChanged: (v) => setState(() => _severity = v ?? _severity),
                  decoration: const InputDecoration(
                    labelText: 'Urgency',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                SwitchListTile(
                  value: _stormSurge,
                  onChanged: (v) => setState(() => _stormSurge = v),
                  title: const Text('Storm Surge'),
                  subtitle:
                      const Text('Mark this request as storm/disaster-related'),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _detailsController,
                  decoration: const InputDecoration(
                    labelText: 'Details',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 14),

                // ✅ Saved properties dropdown (ABOVE address bar)
                _buildPropertyDropdown(),

                // ✅ Address autocomplete (flutter_typeahead v5)
                TypeAheadField<AddressSuggestion>(
                  controller: _addressController,
                  suggestionsCallback: (search) async {
                    return AddressAutocompleteService.fetchSuggestions(search);
                  },
                  itemBuilder: (context, suggestion) {
                    return ListTile(title: Text(suggestion.description));
                  },
                  onSelected: (suggestion) async {
                    // If they pick an address suggestion, treat that as overriding property selection
                    setState(() => _selectedPropertyId = null);

                    _addressController.text = suggestion.description;

                    final coords =
                        await AddressAutocompleteService.fetchLatLngFromPlaceId(
                      suggestion.placeId,
                    );

                    if (!mounted) return;
                    setState(() {
                      _selectedLat = coords?.latitude;
                      _selectedLng = coords?.longitude;
                    });

                    // Best effort: if the suggestion includes a zip, auto-fill it.
                    final m = RegExp(r'\b\d{5}\b')
                        .firstMatch(suggestion.description);
                    if (m != null) {
                      _zipController.text = m.group(0) ?? _zipController.text;
                    }

                    debugPrint('Selected coords: $_selectedLat, $_selectedLng');
                  },
                  builder: (context, controller, focusNode) {
                    return TextFormField(
                      controller: _addressController, // ✅ always use our controller
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText: 'Address',
                        hintText: 'Start typing an address…',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) {
                        // user edited text => previously selected coordinates are no longer valid
                        _selectedLat = null;
                        _selectedLng = null;

                        // If the user edits the address manually, clear property selection
                        if (_selectedPropertyId != null) {
                          setState(() => _selectedPropertyId = null);
                        }
                      },
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Address required'
                          : null,
                    );
                  },
                ),
                const SizedBox(height: 14),

                // ✅ Zip code (required)
                TextFormField(
                  controller: _zipController,
                  decoration: const InputDecoration(
                    labelText: 'Zip code',
                    hintText: 'e.g., 63101',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  validator: _validateZip,
                ),
                const SizedBox(height: 14),

                // Optional unit / apartment number
                TextFormField(
                  controller: _unitController,
                  decoration: const InputDecoration(
                    labelText: 'Apartment / Unit (optional)',
                    hintText: 'Apt 2B, Unit 301, Suite 12',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                // Property type dropdown
                DropdownButtonFormField<String>(
                  initialValue: _propertyType,
                  items: _propertyTypes
                      .map(
                        (t) => DropdownMenuItem<String>(
                          value: t,
                          child: Text(t),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _propertyType = v ?? _propertyType),
                  decoration: const InputDecoration(
                    labelText: 'Property Type',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _accessNotesController,
                  decoration: const InputDecoration(
                    labelText: 'Access notes (optional)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _budgetController,
                  decoration: const InputDecoration(
                    labelText: 'Budget (optional)',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 14),

                OutlinedButton.icon(
                  onPressed: _pickDeadline,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(deadlineLabel),
                ),
                const SizedBox(height: 14),

                OutlinedButton.icon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.photo_library),
                  label: Text(
                    _images.isEmpty
                        ? 'Add photos (optional)'
                        : 'Photos added: ${_images.length}',
                  ),
                ),

                if (_images.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(_images.length, (i) {
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _images[i],
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => _removeImage(i),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ],

                const SizedBox(height: 16),

                FilledButton(
                  onPressed: _isSubmitting
                      ? null
                      : () {
                          FocusScope.of(context).unfocus();
                          _submit();
                        },
                  child: Text(_isSubmitting ? 'Submitting…' : 'Submit Request'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Small helper so we can reuse validator output above without importing extra stuff
extension _StringNullOrEmpty on String? {
  bool get isNullOrEmpty => this == null || this!.trim().isEmpty;
}
