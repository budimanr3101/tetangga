import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:tetangga_app/core/auth/biometric_service.dart';
import 'package:tetangga_app/core/auth/bloc/auth_bloc.dart';
import 'package:tetangga_app/core/auth/bloc/auth_event.dart';
import 'package:tetangga_app/core/auth/bloc/auth_state.dart';
import 'package:tetangga_app/shell/auth/set_password_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';
import 'package:tetangga_app/shell/widgets/ambient_background.dart';

/// Premium dark-themed login page for the Tetangga mobile app.
///
/// Redesign highlights:
/// - Dark OLED background with ambient teal glows
/// - Glassmorphism login card
/// - Animated logo with pulse glow
/// - Smooth cross-fade transitions between phone/password steps
/// - Premium input fields with focus glow
/// - Primary button with teal glow shadow
/// - Glassmorphism biometric button
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with TickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _biometricAvailable = false;
  bool _showPasswordField = false;
  bool _obscurePassword = true;
  String? _phoneError;
  String? _loginError;

  String _checkedPhone = '';
  String? _resolvedTenantId;
  String? _resolvedEmail;

  late final AnimationController _logoPulseController;
  late final AnimationController _cardSlideController;

  @override
  void initState() {
    super.initState();
    _checkBiometric();

    _logoPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _cardSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      lowerBound: 0.0,
      upperBound: 1.0,
    );

    _cardSlideController.forward();
  }

  Future<void> _checkBiometric() async {
    final available = await BiometricService.isAvailable();
    final hasCreds = await BiometricService.hasCredentials();
    if (mounted) setState(() => _biometricAvailable = available && hasCreds);
    if (available && hasCreds) _loginWithBiometric();
  }

  Future<void> _loginWithBiometric() async {
    final authenticated = await BiometricService.authenticate();
    if (!authenticated) return;

    final creds = await BiometricService.getCredentials();
    if (creds == null) return;

    if (mounted) {
      context.read<AuthBloc>().add(
        LoginWithPhoneEvent(
          phone: creds.email,
          password: creds.password,
        ),
      );
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _logoPulseController.dispose();
    _cardSlideController.dispose();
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

    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.length < 10 || cleaned.length > 15) {
      setState(() => _phoneError = 'Format No HP tidak valid');
      return;
    }

    _checkedPhone = phone;
    context.read<AuthBloc>().add(CheckPhoneEvent(phone: phone));
  }

  void _handleLogin() {
    setState(() => _loginError = null);

    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _loginError = 'Password wajib diisi');
      return;
    }

    final loginIdentifier = _resolvedEmail ?? _checkedPhone;
    BiometricService.saveCredentials(loginIdentifier, password);

    context.read<AuthBloc>().add(
      LoginWithPhoneEvent(phone: loginIdentifier, password: password),
    );
  }

  void _resetToPhoneInput() {
    setState(() {
      _showPasswordField = false;
      _phoneError = null;
      _loginError = null;
      _passwordController.clear();
    });
  }

  void _showForgotPasswordSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Lupa Password?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Silakan hubungi Admin RT Anda untuk reset password.',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                if (_checkedPhone.isNotEmpty)
                  Text(
                    'Nomor HP: $_checkedPhone',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textTertiary,
                    ),
                  ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final message = Uri.encodeComponent(
                        'Halo Admin RT, saya lupa password untuk akun $_checkedPhone. Mohon bantuannya untuk reset.',
                      );
                      final url = Uri.parse('https://wa.me/?text=$message');
                      launchUrl(url, mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.chat, size: 20),
                    label: const Text(
                      'Chat WhatsApp Admin',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Tutup',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: AppColors.background,
        extendBodyBehindAppBar: true,
        body: BlocListener<AuthBloc, AuthState>(
          listener: _handleAuthState,
          child: SafeArea(
            child: Stack(
              children: [
                // Subtle background pattern
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.03,
                    child: Image.asset(
                      'assets/images/bg_pattern.png',
                      repeat: ImageRepeat.repeat,
                      fit: BoxFit.none,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height -
                        MediaQuery.of(context).padding.top,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Spacer(flex: 2),
                          _buildLogo(primary),
                          const SizedBox(height: 28),
                          _buildTitle(),
                          const SizedBox(height: 8),
                          _buildSubtitle(),
                          const SizedBox(height: 40),
                          _buildGlassCard(primary),
                          const Spacer(flex: 3),
                        ],
                      ),
                    ),
                  ),
                ),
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
      _resolvedTenantId = result.tenantId;
      _resolvedEmail = result.email;

      if (result.isActive) {
        setState(() {
          _showPasswordField = true;
          _phoneError = null;
        });
      } else if (result.needsSetPassword) {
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
        setState(() => _phoneError =
            'No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan.');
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
  }

  Widget _buildLogo(Color primary) {
    return AnimatedBuilder(
      animation: _logoPulseController,
      builder: (context, child) {
        final scale = 1.0 + (_logoPulseController.value * 0.04);
        final glowOpacity = 0.15 + (_logoPulseController.value * 0.15);
        return Column(
          children: [
            Transform.scale(
              scale: scale,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: glowOpacity),
                      blurRadius: 32,
                      spreadRadius: 4,
                    ),
                    BoxShadow(
                      color: primary.withValues(alpha: 0.4),
                      blurRadius: 8,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.holiday_village,
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTitle() {
    return Text(
      'Tetangga',
      style: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        letterSpacing: -0.5,
        shadows: [
          Shadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildSubtitle() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: Text(
        _showPasswordField
            ? 'Masukkan password Anda'
            : 'Masukkan No HP Anda',
        key: ValueKey<bool>(_showPasswordField),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondary,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildGlassCard(Color primary) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 24,
                spreadRadius: -4,
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.08, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  child: child,
                ),
              );
            },
            child: _showPasswordField
                ? KeyedSubtree(
                    key: const ValueKey('password'),
                    child: _buildPasswordSection(primary),
                  )
                : KeyedSubtree(
                    key: const ValueKey('phone'),
                    child: _buildPhoneSection(primary),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneSection(Color primary) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildLabel('Nomor HP'),
          const SizedBox(height: 8),
          _buildPhoneInput(primary),
          if (_phoneError != null) ...[
            const SizedBox(height: 12),
            _buildErrorMessage(_phoneError!),
          ],
          const SizedBox(height: 24),
          _buildPrimaryButton(
            label: 'Lanjut',
            onPressed: _handleCheckPhone,
            primary: primary,
          ),
          if (_biometricAvailable) ...[
            const SizedBox(height: 16),
            _buildBiometricButton(primary),
          ],
        ],
      ),
    );
  }

  Widget _buildPasswordSection(Color primary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Phone number display chip
        _buildPhoneChip(primary),
        const SizedBox(height: 20),
        _buildLabel('Password'),
        const SizedBox(height: 8),
        _buildPasswordInput(primary),
        if (_loginError != null) ...[
          const SizedBox(height: 12),
          _buildErrorMessage(_loginError!),
        ],
        const SizedBox(height: 24),
        _buildPrimaryButton(
          label: 'Masuk',
          onPressed: _handleLogin,
          primary: primary,
        ),
        const SizedBox(height: 12),
        Center(
          child: GestureDetector(
            onTap: _showForgotPasswordSheet,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Lupa password?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primary.withValues(alpha: 0.85),
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildBackButton(),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.2,
      ),
    );
  }

  Widget _buildPhoneInput(Color primary) {
    return TextFormField(
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _handleCheckPhone(),
      style: const TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
      ),
      decoration: _darkInputDecoration(
        primary: primary,
        hintText: '08123456789',
        prefixIcon: Icons.phone_outlined,
      ),
    );
  }

  Widget _buildPasswordInput(Color primary) {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _handleLogin(),
      autofocus: true,
      style: const TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
      ),
      decoration: _darkInputDecoration(
        primary: primary,
        hintText: 'Password Anda',
        prefixIcon: Icons.lock_outline,
        suffixIcon: IconButton(
          onPressed: () {
            setState(() => _obscurePassword = !_obscurePassword);
          },
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 20,
            color: AppColors.textTertiary,
          ),
        ),
      ),
    );
  }

  InputDecoration _darkInputDecoration({
    required Color primary,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: AppColors.textTertiary,
        fontSize: 14,
      ),
      prefixIcon: Icon(
        prefixIcon,
        size: 20,
        color: AppColors.textTertiary,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.background.withValues(alpha: 0.6),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: primary.withValues(alpha: 0.8),
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  Widget _buildErrorMessage(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            size: 16,
            color: AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.error,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneChip(Color primary) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.phone_outlined,
            size: 18,
            color: primary.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _checkedPhone,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                letterSpacing: 0.2,
              ),
            ),
          ),
          GestureDetector(
            onTap: _resetToPhoneInput,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Ubah',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback onPressed,
    required Color primary,
  }) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        return SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: isLoading ? null : onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              elevation: 0,
              disabledBackgroundColor: primary.withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              shadowColor: primary.withValues(alpha: 0.5),
            ),
            child: isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.3,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildBiometricButton(Color primary) {
    return GestureDetector(
      onTap: _loginWithBiometric,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: primary.withValues(alpha: 0.25),
          ),
          color: Colors.white.withValues(alpha: 0.03),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.fingerprint,
              size: 22,
              color: primary.withValues(alpha: 0.85),
            ),
            const SizedBox(width: 10),
            Text(
              'Masuk dengan Biometrik',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: primary.withValues(alpha: 0.9),
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return Center(
      child: GestureDetector(
        onTap: _resetToPhoneInput,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Gunakan nomor lain',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textTertiary.withValues(alpha: 0.8),
            ),
          ),
        ),
      ),
    );
  }
}
