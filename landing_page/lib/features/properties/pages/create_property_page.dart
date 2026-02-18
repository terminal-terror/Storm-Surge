import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/property_address_field.dart';

class CreatePropertyPage extends StatefulWidget {
  final Map<String, dynamic>? property;

  const CreatePropertyPage({super.key, this.property});

  bool get isEditing => property != null;

  @override
  State<CreatePropertyPage> createState() => _CreatePropertyPageState();
}

class _CreatePropertyPageState extends State<CreatePropertyPage> {
  final _supabase = Supabase.instance.client;

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _unitController = TextEditingController();

  double? _lat;
  double? _lng;

  bool _saving = false;

  bool get _isValid =>
      _nameController.text.trim().isNotEmpty &&
      _addressController.text.trim().isNotEmpty &&
      _lat != null &&
      _lng != null;

  @override
  void initState() {
    super.initState();

    if (widget.isEditing) {
      final p = widget.property!;
      _nameController.text = p['name'] ?? '';
      _addressController.text = p['address'] ?? '';
      _unitController.text = p['unit'] ?? '';
      _lat = (p['lat'] as num?)?.toDouble();
      _lng = (p['lng'] as num?)?.toDouble();
    }

    _nameController.addListener(() => setState(() {}));
    _addressController.addListener(() => setState(() {}));
    _unitController.addListener(() => setState(() {}));
  }

  Future<void> _saveProperty() async {
    if (!_isValid || _saving) return;

    setState(() => _saving = true);

    try {
      final userId = _supabase.auth.currentUser!.id;

final data = {
  'name': _nameController.text.trim(),
  'address': _addressController.text.trim(),
  'unit': _unitController.text.trim().isEmpty ? null : _unitController.text.trim(),
  'lat': _lat,
  'lng': _lng,
  'homeowner_id': userId,
};

final dataWithoutUnit = Map<String, dynamic>.from(data)..remove('unit');try {
  if (widget.isEditing) {
    await _supabase
        .from('properties')
        .update(data)
        .eq('id', widget.property!['id']);
  } else {
    await _supabase.from('properties').insert(data);
  }
} catch (e) {
  // Backwards-compatible fallback if the DB doesn't have the `unit` column yet.
  if (widget.isEditing) {
    await _supabase
        .from('properties')
        .update(dataWithoutUnit)
        .eq('id', widget.property!['id']);
  } else {
    await _supabase.from('properties').insert(dataWithoutUnit);
  }
}

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save property: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteProperty() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Property'),
        content: const Text(
          'This will permanently delete the property and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _supabase
          .from('properties')
          .delete()
          .eq('id', widget.property!['id']);

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete property: $e')),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Property' : 'Add Property'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Property Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            PropertyAddressField(
              controller: _addressController,
              onAddressSelected: ({
                required address,
                required lat,
                required lng,
              }) {
                _lat = lat;
                _lng = lng;
                setState(() {});
              },
            ),

            const SizedBox(height: 12),
            TextField(
              controller: _unitController,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Unit / Apt # (optional)',
                hintText: 'e.g., Apt 3B',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _isValid && !_saving ? _saveProperty : null,
              child: Text(widget.isEditing ? 'Save Changes' : 'Save Property'),
            ),

            if (widget.isEditing) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _deleteProperty,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
                child: const Text('Delete Property'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
