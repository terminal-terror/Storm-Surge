import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/job.dart';
import '../data/address_autocomplete_service.dart';

/// Lets a CLIENT edit an existing job request.
///
/// Mirrors the client request form so the edit experience feels consistent:
/// title/details/category/urgency/address/zip/unit/property_type/coords/deadline/storm_surge.
/// Photos are left unchanged (existing `photo_urls` stay as-is).
class EditJobRequestPage extends StatefulWidget {
  final Job job;

  const EditJobRequestPage({
    super.key,
    required this.job,
  });

  @override
  State<EditJobRequestPage> createState() => _EditJobRequestPageState();
}

class _EditJobRequestPageState extends State<EditJobRequestPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _detailsController = TextEditingController();
  final _addressController = TextEditingController();
  final _zipController = TextEditingController();
  final _unitController = TextEditingController();
  final _accessNotesController = TextEditingController();

  // Dropdown defaults (match request form)
  String _category = 'General Repair';
  String _severity = 'Medium';
  bool _stormSurge = false;

  // Property type (match request form)
  static const List<String> _propertyTypes = <String>[
    'House',
    'Apartment',
    'Condo',
    'Townhouse',
    'Commercial Building',
    'Other',
  ];
  String _propertyType = _propertyTypes.first;

  DateTime? _deadline;
  bool _isSaving = false;

  double? _selectedLat;
  double? _selectedLng;
  @override
  void initState() {
    super.initState();

    final j = widget.job;

    _titleController.text = j.title;
    _detailsController.text = j.description;
    _addressController.text = j.address;
    _zipController.text = (j.zip ?? '').trim();
    _unitController.text = (j.unit ?? '').trim();
    _accessNotesController.text = (j.accessNotes ?? '').trim();

    final damage = j.damageType.trim();
    if (damage.isNotEmpty) _category = damage;

    final urg = j.urgency.trim();
    if (urg.isNotEmpty) _severity = urg;

    _stormSurge = j.stormSurge;

    // Property type: fall back to first if unknown.
    final pt = (j.propertyType ?? '').trim();
    if (pt.isNotEmpty && _propertyTypes.contains(pt)) {
      _propertyType = pt;
    }

    // Keep existing coords unless the user edits address text.
    _selectedLat = j.latitude;
    _selectedLng = j.longitude;

    _deadline = _tryParseDeadline(j.deadline);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    _addressController.dispose();
    _zipController.dispose();
    _unitController.dispose();
    _accessNotesController.dispose();
    super.dispose();
  }

  DateTime? _tryParseDeadline(String? s) {
    if (s == null) return null;
    final t = s.trim();
    if (t.isEmpty) return null;
    try {
      // Handles both "YYYY-MM-DD" and full ISO strings.
      return DateTime.parse(t);
    } catch (_) {
      return null;
    }
  }

  String? _validateZip(String? v) {
    final zip = (v ?? '').trim();
    if (zip.isEmpty) return 'Zip code required';
    if (!RegExp(r'^\d{5}$').hasMatch(zip)) return 'Enter a 5-digit zip';
    return null;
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

  Future<void> _save() async {
    if (_isSaving) return;

    // Force validators to show messages
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fix the highlighted fields.')),
      );
      return;
    }

    // If the user typed/pasted an address (not selected), coords may be null.
    if (_selectedLat == null || _selectedLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an address from the suggestions.'),
        ),
      );
      return;
    }

    if (_deadline == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a deadline')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final supabase = Supabase.instance.client;

      final title = _titleController.text.trim();
      final details = _detailsController.text.trim();
      final address = _addressController.text.trim();
      final zip = _zipController.text.trim();
      final unitRaw = _unitController.text.trim();
      final accessNotes = _accessNotesController.text.trim();

      final deadlineText =
          '${_deadline!.year.toString().padLeft(4, '0')}-'
          '${_deadline!.month.toString().padLeft(2, '0')}-'
          '${_deadline!.day.toString().padLeft(2, '0')}';

      await supabase
          .from('repair_requests')
          .update({
            'title': title,
            'description': details,
            'damage_type': _category,
            'urgency': _severity,
            'address': address,
            'zip': zip,
            'unit': unitRaw.isEmpty ? null : unitRaw,
            'property_type': _propertyType,
            'latitude': _selectedLat,
            'longitude': _selectedLng,
            'deadline': deadlineText,
            'storm_surge': _stormSurge,
            'priority_category': _stormSurge ? 'disaster' : null,
            'access_notes': accessNotes.isEmpty ? null : accessNotes,
          })
          .eq('id', widget.job.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request updated')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
}

  @override
  Widget build(BuildContext context) {
    final deadlineLabel = _deadline == null
        ? 'Select deadline'
        : '${_deadline!.month}/${_deadline!.day}/${_deadline!.year}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Request'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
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
                  DropdownMenuItem(value: 'Electrical', child: Text('Electrical')),
                  DropdownMenuItem(value: 'HVAC', child: Text('HVAC')),
                  DropdownMenuItem(value: 'Roofing', child: Text('Roofing')),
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
                },
                builder: (context, controller, focusNode) {
                  return TextFormField(
                    controller: controller,
                    focusNode: focusNode,
                    decoration: const InputDecoration(
                      labelText: 'Address',
                      hintText: 'Start typing an address…',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      // user edited text => coords no longer trustworthy
                      _selectedLat = null;
                      _selectedLng = null;
                    },
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Address required'
                        : null,
                  );
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _zipController,
                decoration: const InputDecoration(
                  labelText: 'Zip Code',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: _validateZip,
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _unitController,
                decoration: const InputDecoration(
                  labelText: 'Apartment / Unit (optional)',
                  hintText: 'Apt 2B, Unit 301, Suite 12',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),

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

              OutlinedButton.icon(
                onPressed: _pickDeadline,
                icon: const Icon(Icons.calendar_today),
                label: Text(deadlineLabel),
              ),
              const SizedBox(height: 18),

              FilledButton.icon(
                onPressed: _isSaving
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        _save();
                      },
                icon: const Icon(Icons.save),
                label: Text(_isSaving ? 'Saving…' : 'Save Changes'),
              ),
              const SizedBox(height: 10),

              OutlinedButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
