// A simple post-auth landing / redirect-style page
// Mostly invisible to users

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomePage extends StatelessWidget {
  final String role;
  const HomePage({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return Scaffold(
      appBar: AppBar(
        title: Text('Home (${role.toUpperCase()})'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await supabase.auth.signOut();
              if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
            },
          ),
        ],
      ),
      body: Center(
        child: Text(
          'Logged in as ${role.toUpperCase()}',
          style: const TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
