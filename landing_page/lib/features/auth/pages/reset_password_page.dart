import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final supabase = Supabase.instance.client;

  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  bool isLoading = true;
  String? errorText;
  String? successText;

  @override
  void initState() {
    super.initState();
    _bootstrapRecoverySession();
  }

  Future<void> _bootstrapRecoverySession() async {
    try {
      if (kIsWeb) {
        // Supabase puts tokens in the URL fragment (#...)
        // This helper handles it for web recovery links
        try {
          await supabase.auth.getSessionFromUrl(Uri.base);
        } catch (_) {
          // Fallback: parse fragment manually
          final frag = Uri.base.fragment;
          if (frag.isNotEmpty && frag.contains('refresh_token=')) {
            final params = Uri.splitQueryString(frag);
            final refreshToken = params['refresh_token'];

            // IMPORTANT: your SDK expects ONLY ONE positional argument here
            if (refreshToken != null && refreshToken.isNotEmpty) {
              await supabase.auth.setSession(refreshToken);
            }
          }
        }
      }

      if (supabase.auth.currentSession == null) {
        setState(() {
          errorText =
              "This reset link is missing or expired. Please request a new password reset email.";
        });
      }
    } catch (e) {
      setState(() => errorText = e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _updatePassword() async {
    setState(() {
      isLoading = true;
      errorText = null;
      successText = null;
    });

    try {
      final pass = passwordController.text;
      final confirm = confirmController.text;

      if (pass.isEmpty || confirm.isEmpty) throw "Please fill both fields.";
      if (pass != confirm) throw "Passwords do not match.";
      if (pass.length < 6) throw "Password must be at least 6 characters.";

      await supabase.auth.updateUser(UserAttributes(password: pass));

      setState(() => successText = "Password updated! Please log in.");

      // Optional but recommended: sign out after changing password
      await supabase.auth.signOut();

      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
    } on AuthException catch (e) {
      setState(() => errorText = e.message);
    } catch (e) {
      setState(() => errorText = e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  void dispose() {
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Reset Password")),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Set a new password",
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (isLoading) const CircularProgressIndicator(),

                    if (!isLoading) ...[
                      TextField(
                        controller: passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: "New password",
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: confirmController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: "Confirm new password",
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(errorText!, style: const TextStyle(color: Colors.red)),
                        ),
                      ],
                      if (successText != null) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(successText!, style: const TextStyle(color: Colors.green)),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isLoading ? null : _updatePassword,
                          child: const Text("Update password"),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
