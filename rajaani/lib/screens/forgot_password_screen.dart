import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';

const _coral = AppColors.primary;
const _fieldFill = AppColors.field;
const _pageBg = AppColors.background;
const _iconBg = AppColors.infoSoft;

// The 3 logical steps of the "forgot password" flow.
enum _Step { email, otp, reset }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  _Step _step = _Step.email;

  // Step 1 — email
  final _emailController = TextEditingController();

  // Step 2 — 5-digit OTP. One controller + focus node per box so we can
  // auto-jump to the next box as the user types.
  final List<TextEditingController> _otpControllers = List.generate(
    5,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _otpFocusNodes = List.generate(5, (_) => FocusNode());

  // Step 3 — new password
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  // Shows the email prefix like "****@gmail.com" for the OTP subtitle.
  String get _maskedEmail {
    final email = _emailController.text;
    final atIndex = email.indexOf('@');
    if (atIndex <= 0) return '****@gmail.com';
    return '****${email.substring(atIndex)}';
  }

  void _goBack() {
    if (_step == _Step.email) {
      Navigator.of(context).pop(); // leave the whole flow
    } else if (_step == _Step.otp) {
      setState(() => _step = _Step.email);
    } else {
      setState(() => _step = _Step.otp);
    }
  }

  Future<void> _handleEmailNext() async {
    try {
      await AuthService.forgotPassword(email: _emailController.text.trim());

      setState(() => _step = _Step.otp);
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _handleOtpVerify() async {
    final code = _otpControllers.map((c) => c.text).join();

    try {
      await AuthService.verifyOtp(
        email: _emailController.text.trim(),
        code: code,
      );

      setState(() => _step = _Step.reset);
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _handleConfirmReset() async {
    try {
      await AuthService.resetPassword(
        email: _emailController.text.trim(),
        newPassword: _passwordController.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Mot de passe réinitialisé avec succès.")),
      );

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      IconButton(
                        onPressed: _goBack,
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.ink,
                        ),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                      ),
                      const SizedBox(height: 8),
                      _buildProgressDots(),
                      const SizedBox(height: 28),

                      // Swaps content based on the current step.
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: _buildStepContent(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3 dash segments that fill in coral as the user progresses.
  Widget _buildProgressDots() {
    final activeCount = switch (_step) {
      _Step.email => 1,
      _Step.otp => 2,
      _Step.reset => 3,
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          height: 5,
          width: 32,
          decoration: BoxDecoration(
            color: index < activeCount ? _coral : AppColors.line,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }

  // The round badge icon shown above the title on every step.
  Widget _buildBadge(IconData icon) {
    return Center(
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: _iconBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, color: _coral, size: 28),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_step) {
      case _Step.email:
        return _buildEmailStep();
      case _Step.otp:
        return _buildOtpStep();
      case _Step.reset:
        return _buildResetStep();
    }
  }

  Widget _buildEmailStep() {
    return Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBadge(Icons.mark_email_unread_rounded),
        const SizedBox(height: 16),
        const Text(
          'Mot de passe oublié',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'saisissez votre email pour recevoir un code de vérification',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 15),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            hintText: 'Entrez votre e-mail',
            hintStyle: TextStyle(color: AppColors.subtle, fontSize: 14),
            filled: true,
            fillColor: _fieldFill,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildPrimaryButton('Suivant', Icons.arrow_forward, _handleEmailNext),
      ],
    );
  }

  Widget _buildOtpStep() {
    return Column(
      key: const ValueKey('otp'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBadge(Icons.mark_email_unread_rounded),
        const SizedBox(height: 16),
        const Text(
          'Enter OTP',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'un code à 5 chiffres a été envoyé à\n$_maskedEmail',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, fontSize: 15),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(5, (index) => _buildOtpBox(index)),
        ),
        const SizedBox(height: 24),
        _buildPrimaryButton('vérifier', null, _handleOtpVerify),
      ],
    );
  }

  Widget _buildOtpBox(int index) {
    return SizedBox(
      width: 50,
      height: 56,
      child: TextField(
        controller: _otpControllers[index],
        focusNode: _otpFocusNodes[index],
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          counterText: '', // hides the little "0/1" character counter
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.primarySoft),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _coral, width: 1.5),
          ),
        ),
        onChanged: (value) {
          // Auto-advance to the next box, or back on delete.
          if (value.isNotEmpty && index < 4) {
            _otpFocusNodes[index + 1].requestFocus();
          } else if (value.isEmpty && index > 0) {
            _otpFocusNodes[index - 1].requestFocus();
          }
        },
      ),
    );
  }

  Widget _buildResetStep() {
    return Column(
      key: const ValueKey('reset'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBadge(Icons.lock_rounded),
        const SizedBox(height: 16),
        const Text(
          'Réinitialiser votre mot de passe',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            hintText: 'Nouveau mot de passe',
            hintStyle: TextStyle(color: AppColors.subtle, fontSize: 14),
            filled: true,
            fillColor: _fieldFill,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.subtle,
                size: 20,
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildPrimaryButton('Confirmer', null, _handleConfirmReset),
      ],
    );
  }

  Widget _buildPrimaryButton(String label, IconData? icon, VoidCallback onTap) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: _coral,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 6),
              Icon(icon, color: Colors.white, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}
