import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../services/items_service.dart';
import '../services/auth_service.dart' show ApiException;
import 'edit_item_screen.dart';
import 'declare_item_screen.dart';

const _coral = AppColors.primary;
const _coralLight = AppColors.primarySoft;
const _pageBg = AppColors.background;
const _fieldFill = AppColors.field;
const _green = AppColors.success;

class MyPublicationsScreen extends StatefulWidget {
  const MyPublicationsScreen({super.key});

  @override
  State<MyPublicationsScreen> createState() => _MyPublicationsScreenState();
}

class _MyPublicationsScreenState extends State<MyPublicationsScreen> {
  final _searchController = TextEditingController();

  String _selectedFilter = 'Tout';

  List<Item> _items = [];

  bool _isLoading = true;
  String? _errorMessage;

  // Only the item currently being toggled shows a loader.
  int? _togglingItemId;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD ITEMS
  // ============================================================

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await ItemsService.getMyItems();

      if (!mounted) return;

      setState(() {
        _items = items;
      });
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Impossible de charger vos publications.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // MARK AS RESOLVED / REACTIVATE
  // ============================================================

  Future<void> _toggleResolved(Item item) async {
    setState(() {
      _togglingItemId = item.id;
    });

    try {
      await ItemsService.updateItem(
        itemId: item.id,
        isResolved: !item.isResolved,
      );

      await _loadItems();
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) {
        setState(() {
          _togglingItemId = null;
        });
      }
    }
  }

  // ============================================================
  // FILTER + SEARCH
  // ============================================================

  List<Item> get _filteredItems {
    var items = _items;

    // Filter by status.
    if (_selectedFilter == 'Perdus') {
      items = items.where((item) => item.status == 'perdu').toList();
    } else if (_selectedFilter == 'Trouvés') {
      items = items.where((item) => item.status == 'trouve').toList();
    }

    // Search.
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return items;
    }

    return items.where((item) {
      return item.title.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          item.location.toLowerCase().contains(query);
    }).toList();
  }

  // ============================================================
  // OPEN EDIT
  // ============================================================

  Future<void> _openItem(Item item) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => EditItemScreen(item: item)));

    if (!mounted) return;

    await _loadItems();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;

    return Scaffold(
      backgroundColor: _pageBg,

      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // HEADER
              _buildHeader(),

              const SizedBox(height: 16),

              // SEARCH
              _buildSearchField(),

              const SizedBox(height: 12),

              // FILTERS
              _buildFilters(),

              const SizedBox(height: 14),

              // RESULTS COUNT
              _buildResultsHeader(items.length),

              const SizedBox(height: 10),

              // BODY
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 14, 18),
      decoration: BoxDecoration(
        color: _coral,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _coral.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          // BACK
          IconButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            splashRadius: 22,
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: Colors.white,
              size: 19,
            ),
          ),

          const SizedBox(width: 4),

          // ICON
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: Colors.white,
              size: 20,
            ),
          ),

          const SizedBox(width: 10),

          // TITLE
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mes publications',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Gérez vos objets publiés',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH
  // ============================================================

  Widget _buildSearchField() {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.black.withValues(alpha: 0.045)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,

        onChanged: (_) {
          setState(() {});
        },

        decoration: InputDecoration(
          hintText: 'Rechercher une publication...',
          hintStyle: TextStyle(color: AppColors.subtle, fontSize: 13),

          prefixIcon: Icon(Icons.search, color: AppColors.subtle, size: 21),

          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: Icon(Icons.close, color: AppColors.subtle, size: 18),
                )
              : null,

          border: InputBorder.none,

          contentPadding: const EdgeInsets.symmetric(
            vertical: 15,
            horizontal: 4,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // FILTERS
  // ============================================================

  Widget _buildFilters() {
    const filters = ['Tout', 'Perdus', 'Trouvés'];

    return Row(
      children: filters.map((filter) {
        final isSelected = filter == _selectedFilter;

        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedFilter = filter;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected ? _coral : _fieldFill,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                filter,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================
  // RESULTS HEADER
  // ============================================================

  Widget _buildResultsHeader(int count) {
    final hasSearchOrFilter =
        _searchController.text.trim().isNotEmpty || _selectedFilter != 'Tout';

    String label;

    if (hasSearchOrFilter) {
      label = count == 1 ? '1 résultat' : '$count résultats';
    } else {
      label = count == 1 ? '1 publication' : '$count publications';
    }

    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _coral, strokeWidth: 2.5),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    final items = _filteredItems;

    if (items.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      color: _coral,
      backgroundColor: Colors.white,
      onRefresh: _loadItems,
      child: _buildMasonryGrid(items),
    );
  }

  // ============================================================
  // GRID
  // ============================================================

  Widget _buildMasonryGrid(List<Item> items) {
    final left = <Item>[];
    final right = <Item>[];

    for (int i = 0; i < items.length; i++) {
      (i.isEven ? left : right).add(items[i]);
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.only(bottom: 20),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              children: [
                for (final item in left)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildItemCard(item),
                  ),
              ],
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              children: [
                for (final item in right)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildItemCard(item),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ITEM CARD
  // ============================================================

  Widget _buildItemCard(Item item) {
    final isLost = item.status == 'perdu';

    final hasPhoto = item.photos.isNotEmpty;

    final isToggling = _togglingItemId == item.id;

    return Material(
      color: Colors.transparent,

      child: InkWell(
        borderRadius: BorderRadius.circular(18),

        // Tapping the card opens the edit screen.
        onTap: () => _openItem(item),

        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),

            border: Border.all(color: Colors.black.withValues(alpha: 0.035)),

            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 9,
                offset: const Offset(0, 3),
              ),
            ],
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ------------------------------------------------
              // IMAGE
              // ------------------------------------------------
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),

                    child: AspectRatio(
                      aspectRatio: 1.2,

                      child: Container(
                        width: double.infinity,
                        color: Colors.white,

                        child: Opacity(
                          opacity: item.isResolved ? 0.45 : 1,

                          child: hasPhoto
                              ? Image.network(
                                  item.photos.first.imageUrl,
                                  width: double.infinity,
                                  height: double.infinity,

                                  // Keep the complete object visible.
                                  fit: BoxFit.contain,

                                  errorBuilder: (context, error, stackTrace) {
                                    return _buildPhotoFallback();
                                  },
                                )
                              : _buildPhotoFallback(),
                        ),
                      ),
                    ),
                  ),

                  // STATUS
                  Positioned(
                    top: 9,
                    left: 9,
                    child: _buildStatusBadge(item, isLost),
                  ),

                  // PHOTO COUNT
                  if (item.photos.length > 1)
                    Positioned(
                      right: 9,
                      bottom: 9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),

                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.photo_library_outlined,
                              color: Colors.white,
                              size: 11,
                            ),

                            const SizedBox(width: 4),

                            Text(
                              '${item.photos.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),

              // ------------------------------------------------
              // INFORMATION
              // ------------------------------------------------
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // TITLE
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),

                    const SizedBox(height: 5),

                    // CATEGORY
                    if (item.category.isNotEmpty)
                      Row(
                        children: [
                          const Icon(
                            Icons.category_outlined,
                            size: 12,
                            color: _coral,
                          ),

                          const SizedBox(width: 4),

                          Expanded(
                            child: Text(
                              item.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _coral,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 4),

                    // LOCATION
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: AppColors.subtle,
                        ),

                        const SizedBox(width: 4),

                        Expanded(
                          child: Text(
                            item.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 9),

                    // RESOLVED ACTION
                    SizedBox(
                      width: double.infinity,
                      height: 30,

                      child: OutlinedButton(
                        onPressed: isToggling
                            ? null
                            : () => _toggleResolved(item),

                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: item.isResolved ? AppColors.subtle : _coral,
                          ),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),

                        child: isToggling
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _coral,
                                ),
                              )
                            : Text(
                                item.isResolved
                                    ? 'Réactiver'
                                    : 'Marquer résolu',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: item.isResolved
                                      ? AppColors.muted
                                      : _coral,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 6),

                    // EDIT
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Text(
                          'Modifier',
                          style: TextStyle(
                            color: _coral,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(width: 3),

                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 9,
                          color: _coral,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STATUS BADGE
  // ============================================================

  Widget _buildStatusBadge(Item item, bool isLost) {
    // Resolved state takes priority.
    if (item.isResolved) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),

        decoration: BoxDecoration(
          color: AppColors.muted,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 5),
          ],
        ),

        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, size: 12, color: Colors.white),

            SizedBox(width: 4),

            Text(
              'Résolu',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),

      decoration: BoxDecoration(
        color: isLost ? _coral : _green,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 5),
        ],
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLost ? Icons.search : Icons.check_circle_outline,
            size: 12,
            color: Colors.white,
          ),

          const SizedBox(width: 4),

          Text(
            isLost ? 'Perdu' : 'Trouvé',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PHOTO FALLBACK
  // ============================================================

  Widget _buildPhotoFallback() {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: _fieldFill,

      child: const Center(
        child: Icon(Icons.inventory_2_outlined, size: 42, color: _coral),
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    final isSearching =
        _searchController.text.trim().isNotEmpty || _selectedFilter != 'Tout';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),

      children: [
        SizedBox(
          height: 420,

          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),

              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,

                children: [
                  Container(
                    width: 90,
                    height: 90,

                    decoration: BoxDecoration(
                      color: _coralLight,
                      shape: BoxShape.circle,
                    ),

                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: _coral,
                      size: 42,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    isSearching ? 'Aucun résultat' : 'Aucune publication',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    isSearching
                        ? 'Aucune publication ne correspond '
                              'à votre recherche.'
                        : 'Vous n’avez encore publié aucun objet. '
                              'Vos annonces apparaîtront ici.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),

                  if (isSearching) ...[
                    const SizedBox(height: 15),

                    TextButton(
                      onPressed: () {
                        _searchController.clear();

                        setState(() {
                          _selectedFilter = 'Tout';
                        });
                      },

                      child: const Text(
                        'Réinitialiser les filtres',
                        style: TextStyle(
                          color: _coral,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 15),

                    ElevatedButton(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DeclareItemScreen(),
                          ),
                        );

                        if (!mounted) return;

                        await _loadItems();
                      },

                      style: ElevatedButton.styleFrom(
                        backgroundColor: _coral,
                        foregroundColor: Colors.white,
                        elevation: 0,

                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),

                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),

                      child: const Text(
                        'Déclarer votre première annonce',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Container(
              width: 70,
              height: 70,

              decoration: BoxDecoration(
                color: _coralLight,
                shape: BoxShape.circle,
              ),

              child: const Icon(
                Icons.cloud_off_outlined,
                color: _coral,
                size: 32,
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              'Une erreur est survenue',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 7),

            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),

            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: _loadItems,

              icon: const Icon(Icons.refresh, size: 17),

              label: const Text('Réessayer'),

              style: ElevatedButton.styleFrom(
                backgroundColor: _coral,
                foregroundColor: Colors.white,
                elevation: 0,

                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
