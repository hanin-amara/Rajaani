import 'package:flutter/material.dart';
import '../services/token_storage.dart';
import '../services/items_service.dart';
import '../services/auth_service.dart' show ApiException;
import '../services/messaging_service.dart' show formatRelativeTime;
import 'auth_screen.dart';
import 'search_screen.dart';
import 'item_detail_screen.dart';
import 'route_observer.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/brand_mark.dart';

const _coral = AppColors.primary;
const _heroBg = AppColors.primarySoft;

IconData _categoryIcon(String c) {
  switch (c) {
    case 'Électronique':
      return Icons.headphones_rounded;
    case 'Bijoux':
      return Icons.diamond_outlined;
    case 'Documents':
      return Icons.description_outlined;
    case 'Vêtements':
      return Icons.checkroom_rounded;
    case 'Sacs':
      return Icons.work_outline_rounded;
    case 'Clés':
      return Icons.vpn_key_outlined;
    case 'Autres':
      return Icons.category_outlined;
    default:
      return Icons.apps_rounded;
  }
}

// Must match CATEGORY_CHOICES in items/models.py on the backend exactly
// (same accented strings) — "tous" is a Flutter-only value meaning "no
// category filter", not sent as a real category to the API.
const _categories = [
  'tous',
  'Électronique',
  'Bijoux',
  'Documents',
  'Vêtements',
  'Sacs',
  'Clés',
  'Autres',
];

class HomeScreen extends StatefulWidget {
  final String fullName;

  const HomeScreen({super.key, required this.fullName});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  String _selectedCategory = 'tous';

  List<Item> _items = [];
  bool _isLoadingItems = true;
  String? _itemsError;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context) as PageRoute);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // Called automatically whenever the screen that was covering Home gets
  // popped and Home becomes visible again (e.g. tapping "Home" in the
  // bottom nav after marking an item resolved on "Mes publications", or
  // returning from an item's detail/edit screen). This is what makes the
  // feed refresh WITHOUT the user having to pull-to-refresh manually.
  @override
  void didPopNext() {
    _loadItems();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoadingItems = true;
      _itemsError = null;
    });
    try {
      final items = await ItemsService.getItems(category: _selectedCategory);
      if (!mounted) return;
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _itemsError = e.message);
    } finally {
      if (mounted) setState(() => _isLoadingItems = false);
    }
  }

  void _selectCategory(String category) {
    setState(() => _selectedCategory = category);
    _loadItems(); // server-side filtering, matches ItemsService.getItems(category: ...)
  }

  Future<void> _logout() async {
    await TokenStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: const Text('Se déconnecter ?'),
        content: const Text('Voulez-vous vraiment vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (shouldLogout == true && mounted) await _logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadItems,
          child: _buildHomeTab(),
        ),
      ),
    );
  }

  Widget _buildHomeTab() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          _buildGreeting(),
          const SizedBox(height: 16),
          _buildHeroCard(),
          const SizedBox(height: 24),
          _buildFeedHeader(),
          const SizedBox(height: 14),
          _buildCategoryTabs(),
          const SizedBox(height: 16),
          _buildListingsGrid(),
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Row(
        children: [
          const BrandLockup(markSize: 32),
          const Spacer(),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: AppShadows.soft,
            ),
            child: IconButton(
              tooltip: 'Se déconnecter',
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded),
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGreeting() {
    final first = widget.fullName.trim().split(' ').first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            first.isEmpty ? 'Bonjour 👋' : 'Bonjour, $first 👋',
            style: AppTheme.display(size: 27, height: 1.1),
          ),
          const SizedBox(height: 4),
          const Text(
            'Qu\'avez-vous perdu ou trouvé ?',
            style: TextStyle(color: AppColors.muted, fontSize: 14.5),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: Stack(
            children: [
              // decorative radar rings, echoing the splash screen
              Positioned(right: -50, top: -50, child: _ring(170, 0.10)),
              Positioned(right: -20, top: -20, child: _ring(110, 0.16)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 13,
                          color: Color(0xFFFF9C92),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'MOTEUR SÉMANTIQUE IA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Retrouvez vos objets\nperdus, plus vite',
                    style: AppTheme.display(
                      size: 22,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Notre algorithme scanne et compare les photos instantanément.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SearchScreen()),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.coralGradient,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        boxShadow: AppShadows.glow,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lancer une recherche',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ring(double size, double alpha) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.primary.withValues(alpha: alpha * 3),
          width: 1.5,
        ),
        color: AppColors.primary.withValues(alpha: alpha * 0.5),
      ),
    );
  }

  Widget _buildFeedHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Text('Fil des annonces', style: AppTheme.display(size: 19)),
          const Spacer(),
          if (!_isLoadingItems && _itemsError == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_items.length}',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabs() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = category == _selectedCategory;
          final label = category == 'tous' ? 'Tous' : category;
          return GestureDetector(
            onTap: () => _selectCategory(category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.ink : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? AppColors.ink : AppColors.line,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _categoryIcon(category),
                    size: 16,
                    color: isSelected ? Colors.white : AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildListingsGrid() {
    if (_isLoadingItems) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: 310,
          ),
          itemBuilder: (context, index) =>
              const SkeletonBox(height: 310, radius: AppRadius.lg),
        ),
      );
    }
    if (_itemsError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 40,
              color: AppColors.subtle,
            ),
            const SizedBox(height: 12),
            Text(
              _itemsError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            TextButton(onPressed: _loadItems, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 34,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text('Rien ici pour le moment', style: AppTheme.display(size: 17)),
            const SizedBox(height: 4),
            const Text(
              'Aucune annonce dans cette catégorie.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: 310,
        ),
        itemBuilder: (context, index) => _buildListingCard(_items[index]),
      ),
    );
  }

  Widget _buildListingCard(Item item) {
    final isLost = item.status == 'perdu';
    final hasPhoto = item.photos.isNotEmpty;
    final ownerName = item.owner?.fullName ?? 'Utilisateur';
    return GestureDetector(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => ItemDetailScreen(item: item)));
      },
      child: SizedBox(
        height: 310,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.line.withValues(alpha: 0.7)),
            boxShadow: AppShadows.soft,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.lg),
                    ),
                    child: SizedBox(
                      height: 140,
                      width: double.infinity,
                      child: hasPhoto
                          ? Image.network(
                              item.photos.first.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildPhotoFallback(),
                            )
                          : _buildPhotoFallback(),
                    ),
                  ),
                  Positioned(
                    top: 9,
                    left: 9,
                    child: StatusPill(
                      label: item.statusDisplay,
                      isLost: isLost,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.display(
                          size: 14.5,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: AppColors.subtle,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              item.location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.subtle,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(height: 1, color: AppColors.line),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 9,
                            backgroundColor: _heroBg,
                            child: Text(
                              ownerName.isNotEmpty
                                  ? ownerName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                fontSize: 9,
                                color: _coral,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              ownerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            formatRelativeTime(item.createdAt),
                            maxLines: 1,
                            style: const TextStyle(
                              color: AppColors.subtle,
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Shown when an item has no photo yet, or its photo fails to load.
  Widget _buildPhotoFallback() {
    return Container(
      width: double.infinity,
      color: _heroBg,
      child: const Center(
        child: Icon(Icons.inventory_2_outlined, size: 36, color: _coral),
      ),
    );
  }
}
