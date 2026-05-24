import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/biometric_service.dart';
import 'package:tetangga_app/core/auth/bloc/auth_bloc.dart';
import 'package:tetangga_app/core/auth/bloc/auth_event.dart';
import 'package:tetangga_app/core/auth/bloc/auth_state.dart';
import 'package:tetangga_app/shell/auth/set_password_page.dart';

/// Phone-first login page implementing the Onboarding V2 flow.
///
/// Flow:
/// 1. User enters phone number → taps "Lanjut"
/// 2. BLoC checks phone status via check-phone Edge Function
/// 3. Based on status:
///    - "active" → show password field on same page
///    - "unclaimed"/"needs_reset" → navigate to SetPasswordPage
///    - "not_found" → show inline error message
/// 4. If active: user enters password → taps "Masuk" → LoginWithPhoneEvent
/// 5. Biometric login available for returning users
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _biometricAvailable = false;
  bool _showPasswordField = false;
  bool _obscurePassword = true;
  String? _phoneError;
  String? _loginError;

  /// The phone number that was checked (used for login after status = active).
  String _checkedPhone = '';

  /// Tenant ID resolved from check-phone response.
  /// Used by SetPasswordPage for the claim-account call.
  // ignore: unused_field
  String? _resolvedTenantId;

  /// Resolved email from check-phone — used to login when user has a custom email
  /// (admin users created via "Buat Tenant" with real email).
  String? _resolvedEmail;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  Future<void> _checkBiometric() async {
    final available = await BiometricService.isAvailable();
    final hasCreds = await BiometricService.hasCredentials();
    if (mounted) {
      setState(() => _biometricAvailable = available && hasCreds);
    }
    // Auto-trigger biometric if available
    if (available && hasCreds) {
      _loginWithBiometric();
    }
  }

  Future<void> _loginWithBiometric() async {
    final authenticated = await BiometricService.authenticate();
    if (!authenticated) return;

    final creds = await BiometricService.getCredentials();
    if (creds == null) return;

    if (mounted) {
      context.read<AuthBloc>().add(LoginWithPhoneEvent(
            phone: creds.email,
            password: creds.password,
          ));
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleCheckPhone() {
    setState(() {
      _phoneError = null;
      _loginError = null;
    });

    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      setState(() => _phoneError = 'Nomor HP wajib diisi');
      return;
    }

    // Basic phone validation
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.length < 10 || cleaned.length > 15) {
      setState(() => _phoneError = 'Format No HP tidak valid');
      return;
    }

    _checkedPhone = phone;
    context.read<AuthBloc>().add(CheckPhoneEvent(
          phone: phone,
        ));
  }

  void _handleLogin() {
    setState(() => _loginError = null);

    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _loginError = 'Password wajib diisi');
      return;
    }

    // Use resolved email from check-phone if available (handles admin users
    // with real email like "rttesting@gmail.com"), otherwise fall back to
    // phone-to-email mapping inside signInWithPhone.
    final loginIdentifier = _resolvedEmail ?? _checkedPhone;

    // Save credentials for biometric next time
    BiometricService.saveCredentials(loginIdentifier, password);

    context.read<AuthBloc>().add(LoginWithPhoneEvent(
          phone: loginIdentifier,
          password: password,
        ));
  }

  void _resetToPhoneInput() {
    setState(() {
      _showPasswordField = false;
      _phoneError = null;
      _loginError = null;
      _passwordController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: BlocListener<AuthBloc, AuthState>(
        listener: _handleAuthState,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 60),
                _buildLogo(),
                const SizedBox(height: 20),
                _buildTitle(),
                const SizedBox(height: 8),
                _buildSubtitle(),
                const SizedBox(height: 40),
                if (_showPasswordField)
                  _buildPasswordSection()
                else
                  _buildPhoneSection(),
                // Biometric login for returning users
                if (_biometricAvailable && !_showPasswordField) ...[
                  const SizedBox(height: 24),
                  _buildBiometricButton(),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleAuthState(BuildContext context, AuthState state) {
    if (state is AuthPhoneChecked) {
      final result = state.result;
      // Capture the tenant_id and email from the response
      _resolvedTenantId = result.tenantId;
      _resolvedEmail = result.email;

      if (result.isActive) {
        // Show password field on same page
        setState(() {
          _showPasswordField = true;
          _phoneError = null;
        });
      } else if (result.needsSetPassword) {
        // Navigate to SetPasswordPage
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BlocProvider.value(
              value: context.read<AuthBloc>(),
              child: SetPasswordPage(
                displayName: result.displayName ?? '',
                unitLabel: result.unitLabel ?? '',
                phone: _checkedPhone,
                tenantId: result.tenantId ?? '',
              ),
            ),
          ),
        );
      } else if (result.isNotFound) {
        setState(() {
          _phoneError =
              'No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan.';
        });
      }
    } else if (state is AuthError) {
      setState(() {
        if (_showPasswordField) {
          _loginError = state.message;
        } else {
          _phoneError = state.message;
        }
      });
    }
    // AuthAuthenticated is handled by the parent BlocListener in app.dart
  }

  Widget _buildLogo() {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: const Color(0xFF0D9488),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Icon(
        Icons.holiday_village,
        size: 36,
        color: Colors.white,
      ),
    );
  }

  Widget _buildTitle() {
    return const Text(
      'Tetangga',
      style: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: Color(0xFF111827),
        letterSpacing: -0.5,
      ),
    );
  }

  Widget _buildSubtitle() {
    return Text(
      _showPasswordField
          ? 'Masukkan password Anda'
          : 'Masukkan No HP Anda',
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: Color(0xFF6B7280),
        height: 1.5,
      ),
    );
  }

  Widget _buildPhoneSection() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Phone input field
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleCheckPhone(),
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF111827),
            ),
            decoration: InputDecoration(
              labelText: 'Nomor HP',
              hintText: '08123456789',
              prefixIcon: const Icon(Icons.phone_outlined, size: 20),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    const BorderSide(color: Color(0xFF0D9488), width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFEF4444)),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    const BorderSide(color: Color(0xFFEF4444), width: 1.5),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          // Phone error message
          if (_phoneError != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 16,
                  color: Color(0xFFEF4444),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _phoneError!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFEF4444),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          // "Lanjut" button
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final isLoading = state is AuthLoading;
              return SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: isLoading ? null : _handleCheckPhone,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    disabledBackgroundColor:
                        const Color(0xFF0D9488).withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Lanjut',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Show the phone number being used (with edit option)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.phone_outlined, size: 18, color: Color(0xFF6B7280)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _checkedPhone,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _resetToPhoneInput,
                child: const Text(
                  'Ubah',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF0D9488),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Password field
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _handleLogin(),
          autofocus: true,
          style: const TextStyle(
            fontSize: 16,
            color: Color(0xFF111827),
          ),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline, size: 20),
            suffixIcon: IconButton(
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
              ),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFF0D9488), width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFEF4444)),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFFEF4444), width: 1.5),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        // Login error message
        if (_loginError != null) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline,
                size: 16,
                color: Color(0xFFEF4444),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _loginError!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFEF4444),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        // "Masuk" button
        BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            final isLoading = state is AuthLoading;
            return SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: isLoading ? null : _handleLogin,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  disabledBackgroundColor:
                      const Color(0xFF0D9488).withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Masuk',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBiometricButton() {
    return GestureDetector(
      onTap: _loginWithBiometric,
      child: Container(
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: const Color(0xFF0D9488).withValues(alpha: 0.3),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.fingerprint, size: 24, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Text(
              'Masuk dengan Biometrik',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF0D9488),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
