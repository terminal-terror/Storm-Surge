import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/profile/pages/edit_contractor_profile_page.dart';
import 'package:flutter_application_1/features/profile/pages/edit_profile_page.dart';
import 'package:flutter_application_1/features/profile/widgets/contractor_reviews_section.dart';
import 'package:flutter_application_1/ui/widgets/app_avatar.dart';
import 'package:flutter_application_1/features/properties/pages/properties_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final supabase = Supabase.instance.client;

  bool _loading = true;
  String? _error;

  Map<String, dynamic>? _baseProfile; // profiles table
  Map<String, dynamic>? _contractorProfile; // contractor_profiles table

  bool get _isContractor =>
      (_baseProfile?['role'] ?? '').toString().toLowerCase() == 'contractor';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      setState(() {
        _loading = true;
        _error = null;
      });

      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      final base = await supabase
          .from('profiles')
          .select('id, first_name, last_name, full_name, role, email, phone')
          .eq('id', user.id)
          .maybeSingle();

      if (base == null) throw Exception('No profile found for this user.');
      _baseProfile = Map<String, dynamic>.from(base);

      if (_isContractor) {
        final contractor = await supabase
            .from('contractor_profiles')
            .select(
              'company_name, services, service_radius_miles, service_zip_codes, business_url, license_number',
            )
            .eq('contractor_id', user.id)
            .maybeSingle();

        // If missing, create it so edit page works smoothly
        if (contractor == null) {
          await supabase.from('contractor_profiles').upsert({
            'contractor_id': user.id,
          });

          _contractorProfile = {
            'company_name': null,
            'services': null,
            'service_radius_miles': null,
            'service_zip_codes': null,
            'business_url': null,
            'license_number': null,
          };
        } else {
          _contractorProfile = Map<String, dynamic>.from(contractor);
        }
      } else {
        _contractorProfile = null;
      }

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _logout() async {
    try {
      await supabase.auth.signOut();
    } catch (_) {}

    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  Future<void> _openProperties() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PropertiesPage()),
    );
  }

  Future<void> _editContractorProfile() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditContractorProfilePage()),
    );

    if (!mounted) return;
    if (result == true || result == null) {
      await _load();
    }
  }

  Future<void> _editClientProfile() async {
    if (_baseProfile == null) return;

    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditProfilePage(initialProfile: _baseProfile!),
      ),
    );

    if (!mounted) return;
    if (result == true || result == null) {
      await _load();
    }
  }

  String _val(dynamic v, {String fallback = '—'}) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? fallback : s;
  }

  List<String> _splitServices(dynamic v) {
    final s = (v ?? '').toString().trim();
    if (s.isEmpty) return [];
    return s
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Widget _logoutCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.black12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.logout),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Log out',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton(
              onPressed: _logout,
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _propertiesCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.black12),
      ),
      child: ListTile(
        leading: const Icon(Icons.home_work_outlined),
        title: const Text(
          'My Properties',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: const Text('Manage addresses and property details'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _openProperties,
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Colors.black54),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Error:\n\n$_error',
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    if (_baseProfile == null) {
      return const Center(child: Text('No profile found.'));
    }

    final fallbackName =
        '${_val(_baseProfile!['first_name'], fallback: '')} ${_val(_baseProfile!['last_name'], fallback: '')}'
            .trim();
    final name = _val(
      _baseProfile!['full_name'],
      fallback: fallbackName.isEmpty ? (_isContractor ? 'Contractor' : 'User') : fallbackName,
    );

    final email = _val(_baseProfile!['email']);
    final phone = _val(_baseProfile!['phone']);

    // -----------------------
    // Client / non-contractor
    // -----------------------
    if (!_isContractor) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppAvatar(
                        radius: 22,
                        imageUrl: null,
                        fallbackText: name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: _editClientProfile,
                        child: const Text('Edit'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _infoRow('Email', email),
                  const SizedBox(height: 8),
                  _infoRow('Phone', phone),
                  const SizedBox(height: 8),
                  Text(
                    'Tip: Keep your phone number up to date so contractors can reach you quickly.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ✅ Properties moved here (client only)
          _propertiesCard(),

          const SizedBox(height: 16),
          _logoutCard(),
        ],
      );
    }

    // -----------------------
    // Contractor view
    // -----------------------
    final c = _contractorProfile ?? {};
    final company = _val(c['company_name'], fallback: 'Your Company');
    final services = _splitServices(c['services']);
    final radius = _val(c['service_radius_miles'], fallback: '—');
    final zipCodes = _val(c['service_zip_codes'], fallback: '—');
    final license = _val(c['license_number'], fallback: '—');
    final website = _val(c['business_url'], fallback: '—');

    final contractorId = supabase.auth.currentUser?.id;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppAvatar(
                      radius: 22,
                      imageUrl: (c['avatar_url'] ?? '').toString(),
                      fallbackText: name.isNotEmpty ? name[0].toUpperCase() : 'C',
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            company,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            name,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _editContractorProfile,
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _infoRow('Email', email),
                const SizedBox(height: 8),
                _infoRow('Phone', phone),

                const SizedBox(height: 16),
                _infoRow('Service radius (miles)', radius),
                const SizedBox(height: 8),
                _infoRow('Service zip codes', zipCodes),
                const SizedBox(height: 8),
                _infoRow('License #', license),
                const SizedBox(height: 8),
                _infoRow('Website', website),

                const SizedBox(height: 14),
                Text(
                  'Services',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                if (services.isEmpty)
                  Text(
                    'No services listed yet.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Colors.black54),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: services
                        .map(
                          (s) => Chip(
                            label: Text(s),
                            visualDensity: VisualDensity.compact,
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Reviews section (contractor only)
        if (contractorId != null)
          ContractorReviewsSection(contractorId: contractorId),

        const SizedBox(height: 16),
        _logoutCard(),
      ],
    );
  }
}
