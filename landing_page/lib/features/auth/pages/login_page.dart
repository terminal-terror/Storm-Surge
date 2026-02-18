// The login UI + sign-in logic using Supabase Auth.
// Also contains logic to fetch the user role (client vs contractor) and route them into the app
// Links out to Sign Up and Forgot Password
//
// UI updated to match the "blue header + white card" design (rounded fields, pill toggle, pill button).

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/auth/pages/signup_page.dart';
import 'package:flutter_application_1/features/auth/pages/forgot_password_page.dart';
import 'package:flutter_application_1/views/shell.dart';
import 'package:flutter_application_1/ui/app_theme.dart';

const Color _blueA = AppTheme.blueA;
const Color _muted = Color(0xFF6B7280);
const Color _textDark = Color(0xFF0F172A);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final supabase = Supabase.instance.client;

  /// Client (false) | Contractor (true)
  bool isContractor = false;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool _hidePassword = true;
  bool isLoading = false;
  String? errorText;

  @override
  void initState() {
    super.initState();
    emailController.addListener(_clearErrorOnEdit);
    passwordController.addListener(_clearErrorOnEdit);
  }

  void _clearErrorOnEdit() {
    if (errorText != null) setState(() => errorText = null);
  }

  Future<String> _fetchRole(String userId) async {
    final data = await supabase
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();

    if (data == null || data['role'] == null) {
      throw "Your profile isn't ready yet. Please try again in a few seconds.";
    }
    return (data['role'] as String).toLowerCase();
  }

  Future<void> _signIn() async {
    setState(() {
      isLoading = true;
      errorText = null;
    });

    try {
      final email = emailController.text.trim();
      final password = passwordController.text;

      if (email.isEmpty || password.isEmpty) {
        throw "Please enter your email and password.";
      }

      final authResponse = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = authResponse.user;
      if (user == null) {
        throw "Login failed: no user returned.";
      }

      final role = await _fetchRole(user.id);

      final expected = isContractor ? 'contractor' : 'client';
      if (role != expected) {
        await supabase.auth.signOut();
        throw "This account is a ${role.toUpperCase()} account.\n"
            "Please switch to ${role.toUpperCase()} and try again.";
      }

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const Shell()),
      );
    } on AuthException catch (e) {
      setState(() => errorText = e.message);
    } catch (e) {
      setState(() => errorText = e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _goToSignUp() {
    final roleForSignup = isContractor ? 'contractor' : 'client';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SignUpPage(defaultRole: roleForSignup),
      ),
    );
  }

  void _goToForgotPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ForgotPasswordPage()),
    );
  }

  @override
  void dispose() {
    emailController.removeListener(_clearErrorOnEdit);
    passwordController.removeListener(_clearErrorOnEdit);
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // --- Design tokens ---
  static const Color _blueA = Color(0xFF2F66F3);
  static const Color _blueB = Color(0xFF5B8BFF);
  
  static const Color _muted = Color(0xFF64748B);
  static const Color _fieldFill = Color(0xFFF3F6FF);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isNarrow = w < 520;

    return Scaffold(
      body: Stack(
        children: [
          // Background (top gradient + bottom blue strip)
          Column(
            children: [
              Expanded(
                flex: 5,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_blueB, _blueA],
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: Container(color: _blueA),
              ),
            ],
          ),

          // Foreground
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrow ? 16 : 24,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      const SizedBox(height: 14),

                      // Logo in a soft circle (logo image itself should be transparent PNG)
                      Container(
                        height: 200,
                        width: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.25),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 30,
                              spreadRadius: 5,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Image.asset(
                            'assets/storm_surge_logo.png',
                            height: 200,
                            width: 200,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // White card
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: isNarrow ? 18 : 28,
                          vertical: 22,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 28,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _RoleSegmentedControl(
                              isContractor: isContractor,
                              onChanged: (v) {
                                setState(() {
                                  isContractor = v;
                                  errorText = null;
                                });
                              },
                            ),
                            const SizedBox(height: 16),

                            _PillField(
                              controller: emailController,
                              hintText: 'Email',
                              prefixIcon: Icons.person_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                            ),
                            const SizedBox(height: 12),

                            _PillField(
                              controller: passwordController,
                              hintText: 'Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _hidePassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => isLoading ? null : _signIn(),
                              suffix: IconButton(
                                tooltip: _hidePassword ? 'Show password' : 'Hide password',
                                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                                icon: Icon(
                                  _hidePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: _muted,
                                ),
                              ),
                            ),

                            if (errorText != null) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  errorText!,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 18),

                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _signIn,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _blueA,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'LOGIN',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                              ),
                            ),

                            const SizedBox(height: 14),

                            GestureDetector(
                              onTap: isLoading ? null : _goToForgotPassword,
                              child: const Text(
                                'Forgot Password?',
                                style: TextStyle(
                                  color: _muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),

                            GestureDetector(
                              onTap: isLoading ? null : _goToSignUp,
                              child: RichText(
                                text: const TextSpan(
                                  style: TextStyle(
                                    color: _muted,
                                    fontSize: 13.5,
                                  ),
                                  children: [
                                    TextSpan(text: 'Not registered? '),
                                    TextSpan(
                                      text: 'Create an account',
                                      style: TextStyle(
                                        color: _blueA,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    TextSpan(text: '  ›'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),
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

class _RoleSegmentedControl extends StatelessWidget {
  const _RoleSegmentedControl({
    required this.isContractor,
    required this.onChanged,
  });

  final bool isContractor;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          _Segment(
            label: 'Client',
            selected: !isContractor,
            onTap: () => onChanged(false),
          ),
          _Segment(
            label: 'Contractor',
            selected: isContractor,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _blueA : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : _muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _PillField extends StatelessWidget {
  const _PillField({
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.obscureText = false,
    this.suffix,
  });

  final TextEditingController controller;
  final String hintText;
  final IconData prefixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final Widget? suffix;

  static const Color _fieldFill = _LoginPageState._fieldFill;
  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      obscureText: obscureText,
      style: const TextStyle(color: _textDark),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: _muted),
        prefixIcon: Icon(prefixIcon, color: _muted),
        suffixIcon: suffix,
        filled: true,
        fillColor: _fieldFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
