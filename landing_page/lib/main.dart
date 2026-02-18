// Initializes Supabase
// Defines your MaterialApp routes (like /login, /signup_client, /app, /request, etc.)
  // It means you give screens names (paths), and Flutter uses those names to navigate between pages
// Contains AuthGate: if there’s a logged-in user → goes to Shell, otherwise → goes to LoginPage.

import 'package:flutter/material.dart';
import 'package:flutter_application_1/ui/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/auth/home_page.dart';
import 'package:flutter_application_1/features/auth/pages/login_page.dart';
import 'package:flutter_application_1/features/auth/pages/signup_page.dart';
import 'package:flutter_application_1/features/auth/pages/forgot_password_page.dart';
import 'package:flutter_application_1/features/auth/pages/reset_password_page.dart';
import 'package:flutter_application_1/views/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep your existing Supabase init if you already have one.
  // If you currently hardcode url/anonKey, keep that instead of String.fromEnvironment.

  await Supabase.initialize(
  url: 'https://kxaebsfacvxlvvmnpebt.supabase.co',
  anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imt4YWVic2ZhY3Z4bHZ2bW5wZWJ0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Njc2NDkyODMsImV4cCI6MjA4MzIyNTI4M30.K9CndNT9MUt70dgNj1hTy5UVwWfHZRcNiiy3K2oZyG4', // paste the full key
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Storm Surge',
      theme: AppTheme.light(),


      home: const AuthGate(),

      routes: {
        '/home': (_) => const HomePage(role: 'client'),
        '/login': (_) => const LoginPage(),
        '/signup_client': (_) => const SignUpPage(defaultRole: 'client'),
        '/signup_contractor': (_) => const SignUpPage(defaultRole: 'contractor'),
        '/forgot': (_) => const ForgotPasswordPage(),
        '/reset': (_) => const ResetPasswordPage(),
        '/app': (_) => const Shell(),
        '/request': (_) => const Shell(initialShowRequestForm: true),
        '/properties': (_) => const Shell(initialIndex: 4),
      },
    );
  }
}

/// If signed in -> Shell
/// If signed out -> HomePage(role: 'client') (your HomePage requires role)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = Supabase.instance.client.auth.currentUser;

        if (user == null) {
          return const LoginPage();
          }


        return const Shell();
      },
    );
  }
}
