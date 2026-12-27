import 'package:flutter/material.dart';

import '../services/messaging_service.dart';
import 'route_observer.dart';
import 'declare_item_screen.dart';
import '../theme/app_theme.dart';

const _coral = AppColors.primary;
const _textGrey = AppColors.subtle;

class AppBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav>
    with RouteAware {
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final route = ModalRoute.of(context);

    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    _loadUnreadCount();
  }

  // ============================================================
  // UNREAD MESSAGES
  // ============================================================

  Future<void> _loadUnreadCount() async {
    try {
      final count =
          await MessagingService.getTotalUnreadCount();

      if (!mounted) return;

      setState(() {
        _unreadCount = count;
      });
    } catch (_) {
      // Badge is only visual.
    }
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  void _handleTap(BuildContext context, int index) {
    if (index == widget.currentIndex) return;
    widget.onTap(index);
  }

  @override
  void didUpdateWidget(covariant AppBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) _loadUnreadCount();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_rounded, Icons.home_outlined, 'Accueil'),
      (Icons.folder_rounded, Icons.folder_outlined, 'Annonces'),
      (Icons.chat_bubble_rounded, Icons.chat_bubble_outline_rounded, 'Messages'),
      (Icons.person_rounded, Icons.person_outline_rounded, 'Profil'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              Expanded(child: _buildNavItem(context, items, 0)),
              Expanded(child: _buildNavItem(context, items, 1)),
              SizedBox(width: 78, child: _buildDeclareButton(context)),
              Expanded(child: _buildNavItem(context, items, 2)),
              Expanded(child: _buildNavItem(context, items, 3)),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DECLARE BUTTON
  // ============================================================

  Widget _buildDeclareButton(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Transform.translate(
        offset: const Offset(0, -24),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DeclareItemScreen()),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: AppColors.coralGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 5),
                  boxShadow: AppShadows.glow,
                ),
                child: const Icon(Icons.add_rounded,
                    color: Colors.white, size: 30),
              ),
              Transform.translate(
                offset: const Offset(0, 2),
                child: const Text(
                  'Déclarer',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // NAV ITEM
  // ============================================================

  Widget _buildNavItem(
    BuildContext context,
    List<(IconData, IconData, String)> items,
    int index,
  ) {
    final isSelected = index == widget.currentIndex;
    final (filledIcon, outlinedIcon, label) = items[index];
    final showBadge = index == 2 && _unreadCount > 0 && !isSelected;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _handleTap(context, index),
      child: SizedBox(
        height: 72,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon sitting on a soft coral pill when selected.
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: isSelected ? 52 : 40,
                height: 32,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      isSelected ? filledIcon : outlinedIcon,
                      size: 23,
                      color: isSelected ? _coral : _textGrey,
                    ),
                    if (showBadge)
                      Positioned(
                        right: isSelected ? 8 : 2,
                        top: -2,
                        child: Container(
                          constraints: const BoxConstraints(
                              minWidth: 17, minHeight: 17),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: _coral,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Center(
                            child: Text(
                              _unreadCount > 9 ? '9+' : '$_unreadCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: isSelected ? AppColors.ink : _textGrey,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
