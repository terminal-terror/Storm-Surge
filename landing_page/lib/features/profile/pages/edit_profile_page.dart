import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EditProfilePage extends StatefulWidget {
  final Map<String, dynamic> initialProfile;

  const EditProfilePage({super.key, required this.initialProfile});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final supabase = Supabase.instance.client;

  late final TextEditingController firstNameController;
  late final TextEditingController lastNameController;
  late final TextEditingController phoneController;

  bool isSaving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    firstNameController = TextEditingController(
      text: (widget.initialProfile['first_name'] ?? '').toString(),
    );
    lastNameController = TextEditingController(
      text: (widget.initialProfile['last_name'] ?? '').toString(),
    );
    phoneController = TextEditingController(
      text: (widget.initialProfile['phone'] ?? '').toString(),
    );
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  String _onlyDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

  bool _looksLikePhone(String input) {
    final digits = _onlyDigits(input);
    // allow empty (optional), otherwise require 10+ digits
    return digits.isEmpty || digits.length >= 10;
  }

  Future<void> _save() async {
    try {
      setState(() {
        isSaving = true;
        error = null;
      });

      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      final first = firstNameController.text.trim();
      final last = lastNameController.text.trim();
      final phone = phoneController.text.trim();

      if (first.isEmpty) throw Exception('First name is required.');
      if (last.isEmpty) throw Exception('Last name is required.');
      if (!_looksLikePhone(phone)) {
        throw Exception('Please enter a valid phone number (10+ digits), or leave it blank.');
      }

      final updates = <String, dynamic>{
        'first_name': first,
        'last_name': last,
        'full_name': '$first $last',
        'phone': phone.isEmpty ? null : phone,
        // NOTE: email + role typically should NOT be editable here
      };

      await supabase.from('profiles').update(updates).eq('id', user.id);

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        error = e.toString();
        isSaving = false;
      });
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    final email = (widget.initialProfile['email'] ?? '').toString();
    final role = (widget.initialProfile['role'] ?? '').toString();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: isSaving ? null : _save,
            child: isSaving
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null) ...[
            Text(error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
          ],

          _label('First name'),
          TextField(
            controller: firstNameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),

          _label('Last name'),
          TextField(
            controller: lastNameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),

          _label('Phone (optional)'),
          TextField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\-\s]')),
            ],
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
              hintText: '(555) 555-5555',
            ),
          ),
          const SizedBox(height: 14),

          _label('Email (read-only)'),
          TextField(
            readOnly: true,
            controller: TextEditingController(text: email),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),

          _label('Role (read-only)'),
          TextField(
            readOnly: true,
            controller: TextEditingController(text: role),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 18),

          ElevatedButton(
            onPressed: isSaving ? null : _save,
            child: Text(isSaving ? 'Saving...' : 'Save Changes'),
          ),
        ],
      ),
    );
  }
}
