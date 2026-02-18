import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SignUpPage extends StatefulWidget {
  final String defaultRole; // 'contractor' or 'client'

  const SignUpPage({super.key, required this.defaultRole});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final supabase = Supabase.instance.client;

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool rememberMe = true;
  bool isLoading = false;
  String? errorText;
  String? successText;

  bool get _isClient => widget.defaultRole.trim().toLowerCase() == 'client';

  bool _looksLikePhone(String input) {
    // Very lightweight validation: at least 10 digits.
    final digits = input.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10;
  }

  Future<void> _signUp() async {
    setState(() {
      isLoading = true;
      errorText = null;
      successText = null;
    });

    try {
      final first = firstNameController.text.trim();
      final last = lastNameController.text.trim();
      final phone = phoneController.text.trim();
      final email = emailController.text.trim();
      final password = passwordController.text;

      if (first.isEmpty || last.isEmpty) {
        throw "Please enter your first and last name.";
      }
      if (email.isEmpty) {
        throw "Please enter your email.";
      }

      if (_isClient) {
        if (phone.isEmpty) {
          throw "Please enter your phone number.";
        }
        if (!_looksLikePhone(phone)) {
          throw "Please enter a valid phone number (at least 10 digits).";
        }
      }

      if (password.length < 6) {
        throw "Password must be at least 6 characters.";
      }

      final role = widget.defaultRole.trim().toLowerCase();

      // Pass role + names (+ phone for client) into user metadata
      final res = await supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'role': role,
          'first_name': first,
          'last_name': last,
          'full_name': '$first $last',
          if (_isClient) 'phone': phone,
        },
      );

      final user = res.user;
      if (user == null) {
        throw "Signup succeeded but no user was returned.";
      }

      setState(() {
        successText =
            "Account created! Please check your email to confirm (if required), then log in.";
      });

      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 900));
      await supabase.auth.signOut();
      if (!mounted) return;
      Navigator.pop(context);
    } on AuthException catch (e) {
      setState(() => errorText = e.message);
    } catch (e) {
      setState(() => errorText = e.toString());
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Column(
        children: [
          const _StormSurgeTopBar(),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      const Text(
                        "Create your account",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _LabeledField(
                                    label: "First name",
                                    child: TextField(
                                      controller: firstNameController,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: _LabeledField(
                                    label: "Last name",
                                    child: TextField(
                                      controller: lastNameController,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // ✅ Client-only phone field
                            if (_isClient) ...[
                              _LabeledField(
                                label: "Phone number",
                                child: TextField(
                                  controller: phoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9+()\-\s]'),
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                    hintText: "(555) 555-5555",
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            _LabeledField(
                              label: "Email",
                              child: TextField(
                                controller: emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _LabeledField(
                              label: "Password",
                              child: TextField(
                                controller: passwordController,
                                obscureText: true,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => isLoading ? null : _signUp(),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              children: const [
                                Text("By clicking Create Account, you agree to the "),
                                Text(
                                  "Terms of Use",
                                  style: TextStyle(
                                    color: Colors.blue,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                                Text(" and "),
                                Text(
                                  "Privacy Policy",
                                  style: TextStyle(
                                    color: Colors.blue,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                                Text("."),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Checkbox(
                                  value: rememberMe,
                                  onChanged: (v) =>
                                      setState(() => rememberMe = v ?? true),
                                ),
                                const Text("Remember me"),
                              ],
                            ),
                            if (errorText != null) ...[
                              const SizedBox(height: 8),
                              Text(errorText!, style: const TextStyle(color: Colors.red)),
                            ],
                            if (successText != null) ...[
                              const SizedBox(height: 8),
                              Text(successText!, style: const TextStyle(color: Colors.green)),
                            ],
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _signUp,
                                style: ElevatedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Text("Create Account"),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              "Signing up as: ${widget.defaultRole.toUpperCase()}",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ─────────────────────────────
   UI Helper Widgets
   ───────────────────────────── */

class _StormSurgeTopBar extends StatelessWidget {
  const _StormSurgeTopBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/new_logo_text.png',
            height: 32,
            fit: BoxFit.contain,
          ),
          const Spacer(),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Log in',
              style: TextStyle(color: Colors.blue),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;

  const _LabeledField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
