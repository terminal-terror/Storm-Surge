import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'create_property_page.dart';


class PropertiesPage extends StatefulWidget {
  const PropertiesPage({super.key});

  @override
  State<PropertiesPage> createState() => _PropertiesPageState();
}

class _PropertiesPageState extends State<PropertiesPage> {
  final _db = Supabase.instance.client;

  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _properties = [];

  @override
  void initState() {
    super.initState();
    _loadProperties();
  }

  Future<void> _loadProperties() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = _db.auth.currentUser;
      if (user == null) throw 'Not authenticated';

      List<dynamic> rows;
      try {
        rows = await _db
            .from('properties')
            .select('id, name, address, unit, lat, lng, created_at')
            .eq('homeowner_id', user.id)
            .order('created_at', ascending: false);
      } catch (e) {
        // Backwards-compatible fallback if the DB doesn't have the `unit` column yet.
        rows = await _db
            .from('properties')
            .select('id, name, address, lat, lng, created_at')
            .eq('homeowner_id', user.id)
            .order('created_at', ascending: false);
      }

      _properties = List<Map<String, dynamic>>.from(rows);
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _openAddProperty() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CreatePropertyPage(),
      ),
    ).then((_) => _loadProperties());
  }

  Future<void> _openEditProperty(Map<String, dynamic> property) async {
    final changed = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePropertyPage(property: property),
      ),
    );

    if (changed == true) {
      _loadProperties();
    }
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.home_work_outlined, size: 64, color: Colors.black45),
            const SizedBox(height: 16),
            const Text(
              'No properties yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add a property to quickly request repairs later.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _openAddProperty,
              child: const Text('Add Property'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _propertyCard(Map<String, dynamic> p) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        leading: const Icon(Icons.home),
        title: Text(
          p['name'] ?? 'Unnamed Property',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(_formatAddress(p)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openEditProperty(p),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Error loading properties\n\n$_error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadProperties,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddProperty,
        tooltip: 'Add Property',
        child: const Icon(Icons.add),
      ),
      body: _properties.isEmpty
          ? _emptyState()
          : ListView(
              padding: const EdgeInsets.only(top: 16, bottom: 80),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'My Properties',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                for (final p in _properties) _propertyCard(p),
              ],
            ),
    );
  }

  String _formatAddress(Map<String, dynamic> p) {
    final address = (p['address'] ?? '').toString();
    final unit = (p['unit'] ?? '').toString().trim();

    if (unit.isEmpty) {
      return address;
    }

    return '$address • $unit';
  }

}
