import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_bottom_nav.dart';
import 'home_screen.dart';
import 'messages_screen.dart';
import 'my_publications_screen.dart';
import 'profile_screen.dart';

/// The single main screen: the bottom navigation bar stays in place and only
/// the content above it changes (with a soft fade, no page transition).
class MainShell extends StatefulWidget {
  final String fullName;

  const MainShell({super.key, required this.fullName});

  /// Switch tab from anywhere: 0 Accueil, 1 Annonces, 2 Messages, 3 Profil.
  static final ValueNotifier<int> tab = ValueNotifier<int>(0);
  static void goTo(int index) => tab.value = index;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  @override
  void initState() {
    super.initState();
    MainShell.tab.value = 0;
    MainShell.tab.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    MainShell.tab.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  Widget _page(int index) {
    switch (index) {
      case 1:
        return const MyPublicationsScreen();
      case 2:
        return const MessagesScreen();
      case 3:
        return const ProfileScreen();
      default:
        return HomeScreen(fullName: widget.fullName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = MainShell.tab.value;
    return PopScope(
      // Back on another tab returns to Accueil; on Accueil it leaves the app.
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) MainShell.goTo(0);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: KeyedSubtree(
            key: ValueKey(index),
            child: _page(index),
          ),
        ),
        bottomNavigationBar: AppBottomNav(
          currentIndex: index,
          onTap: MainShell.goTo,
        ),
      ),
    );
  }
}
