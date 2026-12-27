import 'package:flutter/material.dart';
import 'auth_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/brand_mark.dart';

// A simple data holder for each onboarding page's content.
class _OnboardPage {
  final String image;
  final String title;
  final String subtitle;

  const _OnboardPage({
    required this.image,
    required this.title,
    required this.subtitle,
  });
}

const _pages = [
  _OnboardPage(
    image: 'assets/images/onboarding_1.png',
    title: 'Déclarez en un clic',
    subtitle: 'Perdu ou trouvé, rassemblez toutes vos recherches ici',
  ),
  _OnboardPage(
    image: 'assets/images/onboarding_2.png',
    title: "L'IA mène l'enquête",
    subtitle: 'Comparaison automatique par image pour un résultat instantané',
  ),
  _OnboardPage(
    image: 'assets/images/onboarding_3.png',
    title: 'Rajja3ni !',
    subtitle: 'Augmentez vos chances de récupérer ce qui vous appartient',
  ),
];


class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  bool get _isLastPage => _currentPage == _pages.length - 1;

  void _goToNextPage() {
    if (_isLastPage) {
      _finishOnboarding();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _finishOnboarding() {
    // "Ignorer" and "Commencer" both go to signup; from there the user can
    // switch to the login screen.
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => const AuthScreen(startOnSignup: true)));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 12, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const BrandLockup(markSize: 30),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _isLastPage ? 0 : 1,
                    child: IgnorePointer(
                      ignoring: _isLastPage,
                      child: TextButton(
                        onPressed: _finishOnboarding,
                        child: const Text('Sauter'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 280,
                          width: double.infinity,
                          child: Center(
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.mode(
                                AppColors.background,
                                BlendMode.multiply,
                              ),
                              child: Image.asset(
                                page.image,
                                height: 250,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          page.title,
                          textAlign: TextAlign.center,
                          style: AppTheme.display(size: 29, height: 1.1),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          page.subtitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15.5,
                            color: AppColors.muted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Row(
                children: [
                  _buildDots(),
                  const Spacer(),
                  SizedBox(
                    width: _isLastPage ? 190 : 60,
                    child: _isLastPage
                        ? AppButton(
                            label: 'Commencer',
                            dark: true,
                            trailingIcon: Icons.arrow_forward_rounded,
                            onPressed: _finishOnboarding,
                          )
                        : _buildNextCircleButton(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDots() {
    return Row(
      children: List.generate(_pages.length, (index) {
        final isActive = index == _currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(right: 6),
          height: 8,
          width: isActive ? 28 : 8,
          decoration: BoxDecoration(
            color: isActive ? AppColors.primary : AppColors.line,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  Widget _buildNextCircleButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onTap: _goToNextPage,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.ink,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
        ),
      ),
    );
  }
}
