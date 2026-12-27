import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/token_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'forgot_password_screen.dart';
import 'main_shell.dart';
import 'signup_otp_screen.dart';

/// One single screen for both "Se connecter" and "S'inscrire".
/// Switching only animates the form in place — no page transition.
class AuthScreen extends StatefulWidget {
  final String? prefilledEmail;
  final bool startOnSignup;

  const AuthScreen({
    super.key,
    this.prefilledEmail,
    this.startOnSignup = false,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _isSignup = widget.startOnSignup;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _acceptedTerms = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.prefilledEmail != null) {
      _emailController.text = widget.prefilledEmail!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _setMode(bool signup) {
    if (signup == _isSignup || _isLoading) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSignup = signup);
  }

  // ---------------------------------------------------------------- LOGIN
  Future<void> _handleLogin() async {
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      _showError('Veuillez remplir tous les champs.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final result = await AuthService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      await TokenStorage.save(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => MainShell(fullName: result.fullName)),
        (route) => false,
      );
    } on ApiException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --------------------------------------------------------------- SIGNUP
  Future<void> _handleSignup() async {
    if (_nameController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      _showError('Veuillez remplir tous les champs.');
      return;
    }
    if (!_acceptedTerms) {
      _showError("Veuillez accepter les conditions d'utilisation");
      return;
    }

    setState(() => _isLoading = true);
    try {
      final result = await AuthService.register(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        password: _passwordController.text,
      );

      // Account is INACTIVE until the email is verified.
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SignupOtpScreen(email: result.email),
        ),
      );
    } on ApiException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
    );
  }

  // ------------------------------------------------------------------ UI
  /// Shows [child] only when [show] is true, growing/fading smoothly.
  Widget _reveal(bool show, Widget child) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: show
            ? KeyedSubtree(key: const ValueKey('on'), child: child)
            : const SizedBox(key: ValueKey('off'), width: double.infinity),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: _isSignup ? 'Créer un compte' : 'Bon retour !',
      subtitle: _isSignup
          ? "Rejoignez la communauté, c'est gratuit"
          : 'Connectez-vous pour retrouver vos objets',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ModeSwitch(isSignup: _isSignup, onChanged: _setMode),
          const SizedBox(height: 24),

          // Signup only
          _reveal(
            _isSignup,
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: AppTextField(
                controller: _nameController,
                label: 'Nom complet',
                hint: 'Prénom et nom',
                icon: Icons.person_outline_rounded,
              ),
            ),
          ),

          AppTextField(
            controller: _emailController,
            label: 'Adresse e-mail',
            hint: 'vous@exemple.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),

          // Signup only
          _reveal(
            _isSignup,
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: AppTextField(
                controller: _phoneController,
                label: 'Téléphone',
                hint: '20 123 456',
                icon: Icons.phone_iphone_rounded,
                keyboardType: TextInputType.phone,
              ),
            ),
          ),

          const SizedBox(height: 16),
          AppTextField(
            controller: _passwordController,
            label: 'Mot de passe',
            hint: _isSignup ? 'Choisissez un mot de passe solide' : '••••••••',
            icon: Icons.lock_outline_rounded,
            obscureText: _obscurePassword,
            onToggleObscure: () =>
                setState(() => _obscurePassword = !_obscurePassword),
          ),

          // Login only: remember me + forgot password
          _reveal(
            !_isSignup,
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _rememberMe = !_rememberMe),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: _rememberMe,
                            onChanged: (v) =>
                                setState(() => _rememberMe = v ?? false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('Se souvenir de moi',
                            style: TextStyle(
                                fontSize: 12.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _handleForgotPassword,
                    child: const Text(
                      'Mot de passe oublié ?',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Signup only: terms
          _reveal(
            _isSignup,
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _acceptedTerms = !_acceptedTerms),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: _acceptedTerms,
                        onChanged: (v) =>
                            setState(() => _acceptedTerms = v ?? false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: RichText(
                        text: const TextSpan(
                          style: TextStyle(
                              color: AppColors.muted, fontSize: 12.5),
                          children: [
                            TextSpan(text: "J'accepte les "),
                            TextSpan(
                              text: "Conditions d'Utilisation",
                              style: TextStyle(
                                color: AppColors.ink,
                                decoration: TextDecoration.underline,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 26),
          AppButton(
            label: _isSignup ? "S'inscrire" : 'Se connecter',
            loading: _isLoading,
            onPressed: _isSignup ? _handleSignup : _handleLogin,
            trailingIcon: Icons.arrow_forward_rounded,
          ),
        ],
      ),
    );
  }
}

/// Animated two-segment pill: "Se connecter" | "S'inscrire".
class _ModeSwitch extends StatelessWidget {
  final bool isSignup;
  final ValueChanged<bool> onChanged;

  const _ModeSwitch({required this.isSignup, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: isSignup ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.md - 2),
                  boxShadow: AppShadows.soft,
                ),
              ),
            ),
          ),
          Row(
            children: [
              _segment('Se connecter', !isSignup, () => onChanged(false)),
              _segment("S'inscrire", isSignup, () => onChanged(true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segment(String label, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: active ? AppColors.ink : AppColors.subtle,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}
