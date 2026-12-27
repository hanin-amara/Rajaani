import 'dart:async';
import '../theme/app_theme.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/items_service.dart';
import '../services/auth_service.dart' show ApiException;
import 'item_detail_screen.dart';

const _coral = AppColors.primary;
const _coralLight = AppColors.primarySoft;
const _pageBg = AppColors.background;
const _fieldFill = AppColors.field;

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  String _selectedFilter = 'Tout';

  final List<File> _photos = [];
  List<Item> _results = [];

  bool _isSearching = false;
  bool _hasSearched = false;
  int _displayLimit = 4; // Limite initiale à 4 publications

  String? _errorMessage;

  static const int _maxPhotos = 5;

  Timer? _debounce;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _runSearch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // Recherche différée pendant la saisie
  void _onSearchChanged(String value) {
    setState(() {});

    _debounce?.cancel();
    _requestId++;

    _debounce = Timer(const Duration(milliseconds: 400), _runSearch);
  }

  // Sélection des photos
  Future<void> _pickPhotos() async {
    if (_photos.length >= _maxPhotos) {
      _showMessage('Vous pouvez sélectionner 5 photos maximum.');
      return;
    }

    try {
      final picked = await _imagePicker.pickMultiImage(
        maxWidth: 1200,
        imageQuality: 85,
      );

      if (picked.isEmpty || !mounted) return;

      final remaining = _maxPhotos - _photos.length;

      setState(() {
        _photos.addAll(picked.take(remaining).map((image) => File(image.path)));
      });

      _runSearch();
    } catch (e) {
      _showMessage('Impossible de sélectionner les photos.');
    }
  }

  // Supprimer une photo
  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
    });

    _runSearch();
  }

  // Supprimer toutes les photos
  void _clearPhotos() {
    setState(() {
      _photos.clear();
    });

    _runSearch();
  }

  // Message temporaire
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _coral,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Recherche principale
  Future<void> _runSearch() async {
    _debounce?.cancel();

    final currentRequest = ++_requestId;

    if (!mounted) return;

    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _displayLimit = 4; // Réinitialiser la limite à chaque nouvelle recherche
    });

    String? status;

    if (_selectedFilter == 'Perdus') {
      status = 'perdu';
    } else if (_selectedFilter == 'Trouvés') {
      status = 'trouve';
    }

    try {
      final List<Item> results;

      if (_photos.isNotEmpty) {
        results = await _visualSearch(status);
      } else {
        results = await ItemsService.getItems(
          status: status,
          query: _searchController.text.trim(),
        );
      }

      if (!mounted || currentRequest != _requestId) return;

      setState(() {
        _results = results;
        _hasSearched = true;
      });
    } on ApiException catch (e) {
      if (!mounted || currentRequest != _requestId) return;

      setState(() {
        _errorMessage = e.message;
        _hasSearched = true;
      });
    } catch (e) {
      if (!mounted || currentRequest != _requestId) return;

      setState(() {
        _errorMessage = 'Une erreur est survenue. Veuillez réessayer.';
        _hasSearched = true;
      });
    } finally {
      if (mounted && currentRequest == _requestId) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  // Recherche visuelle avec IA / CLIP
  Future<List<Item>> _visualSearch(String? status) async {
    final perPhoto = await Future.wait(
      _photos.map((photo) => ItemsService.searchByPhoto(photo)),
    );

    final bestById = <int, Item>{};

    for (final items in perPhoto) {
      for (final item in items) {
        final existing = bestById[item.id];

        if (existing == null ||
            (item.similarity ?? 0) > (existing.similarity ?? 0)) {
          bestById[item.id] = item;
        }
      }
    }

    var merged = bestById.values.toList();

    if (status != null) {
      merged = merged.where((item) => item.status == status).toList();
    }

    merged.sort((a, b) => (b.similarity ?? 0).compareTo(a.similarity ?? 0));

    return merged;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 15, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSearchField(),
                    const SizedBox(height: 22),
                    _buildAiCard(),
                    const SizedBox(height: 22),
                    _buildFilters(),
                    const SizedBox(height: 20),
                    _buildResultsHeader(),
                    const SizedBox(height: 14),
                    _buildResultsList(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 18, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Retour',
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.ink,
              size: 19,
            ),
          ),
          const SizedBox(width: 6),
          Text('Rechercher un objet', style: AppTheme.display(size: 20)),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(fontSize: 14, color: AppColors.ink),
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _runSearch(),
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: 'Mot clé, lieu, couleur...',
          hintStyle: const TextStyle(color: AppColors.subtle, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: _coral, size: 21),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                    _runSearch();
                  },
                  icon: const Icon(Icons.close, size: 18),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 12,
          ),
        ),
      ),
    );
  }

  // Carte de recherche intelligente
  Widget _buildAiCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _coralLight, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _coralLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.auto_awesome, color: _coral, size: 19),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recherche intelligente',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Analyse visuelle par intelligence artificielle',
                      style: TextStyle(color: AppColors.muted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _photos.isNotEmpty ? _coralLight : _fieldFill,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _photos.isEmpty ? 'INACTIF' : 'ACTIF',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: _photos.isEmpty ? AppColors.muted : _coral,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: _pickPhotos,
            child: DottedContainer(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 12,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: _coralLight,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.cloud_upload_outlined,
                        color: _coral,
                        size: 26,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Rechercher par photo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Ajoutez une photo pour trouver des objets similaires.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.subtle, fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Ajouter une image  +',
                      style: TextStyle(
                        color: _coral,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_photos.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_photos.length} photo(s) sélectionnée(s)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton(
                  onPressed: _clearPhotos,
                  child: const Text(
                    'Tout supprimer',
                    style: TextStyle(color: _coral, fontSize: 11),
                  ),
                ),
              ],
            ),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 9),
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Image.file(
                          _photos[index],
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => _removePhoto(index),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            '$_maxPhotos photos maximum',
            style: TextStyle(color: AppColors.subtle, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  // Filtres
  Widget _buildFilters() {
    final filters = ['Tout', 'Perdus', 'Trouvés'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Explorer les publications',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: filters.map((filter) {
            final isSelected = filter == _selectedFilter;

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedFilter = filter;
                    });
                    _runSearch();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: isSelected ? _coral : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? _coral : AppColors.line,
                      ),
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
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // En-tête des résultats
  Widget _buildResultsHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Résultats',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        if (_photos.isNotEmpty)
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: _coral, size: 14),
              SizedBox(width: 5),
              Text(
                'Recherche IA',
                style: TextStyle(
                  color: _coral,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          )
        else
          Text(
            '${_results.length} publication(s)',
            style: TextStyle(color: AppColors.subtle, fontSize: 11),
          ),
      ],
    );
  }

  // Affichage des résultats avec limitation et bouton "Voir plus"
  Widget _buildResultsList() {
    if (_isSearching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 45),
        child: Center(
          child: CircularProgressIndicator(color: _coral, strokeWidth: 2.5),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 40, color: _coral),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _runSearch,
              child: const Text(
                'Réessayer',
                style: TextStyle(color: _coral, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: _coralLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: _coral,
                size: 30,
              ),
            ),
            const SizedBox(height: 13),
            Text(
              _hasSearched ? 'Aucun résultat trouvé' : 'Recherchez un objet',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Text(
              _photos.isNotEmpty
                  ? 'Essayez avec une autre photo.'
                  : 'Essayez un autre mot-clé ou modifiez les filtres.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.subtle, fontSize: 11.5),
            ),
          ],
        ),
      );
    }

    final displayedResults = _results.take(_displayLimit).toList();
    final hasMore = _displayLimit < _results.length;

    return Column(
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.78,
          ),
          itemCount: displayedResults.length,
          itemBuilder: (context, index) {
            return _buildResultCard(displayedResults[index]);
          },
        ),
        if (hasMore) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                setState(() {
                  _displayLimit +=
                      4; // Affiche 4 publications de plus à chaque clic
                });
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _coral),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: const Text(
                'Voir plus',
                style: TextStyle(
                  color: _coral,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // Carte compacte et uniforme d'un objet avec taille fixe
  Widget _buildResultCard(Item item) {
    final isLost = item.status == 'perdu';
    final hasPhoto = item.photos.isNotEmpty;

    return GestureDetector(
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => ItemDetailScreen(item: item)));
      },
      child: Container(
        height: 255,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 7,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image avec hauteur fixe
            SizedBox(
              height: 130,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  hasPhoto
                      ? Image.network(
                          item.photos.first.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) {
                            return _buildPhotoFallback();
                          },
                        )
                      : _buildPhotoFallback(),

                  // Badge perdu / trouvé
                  Positioned(
                    top: 7,
                    left: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isLost ? _coral : AppColors.ink,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        item.statusDisplay,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  // Score de similarité IA
                  if (item.similarity != null)
                    Positioned(
                      bottom: 7,
                      right: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.auto_awesome,
                              size: 10,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${(item.similarity! * 100).round()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Informations de la carte
            Padding(
              padding: const EdgeInsets.all(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.muted, fontSize: 10),
                  ),
                  const SizedBox(height: 6),

                  // Localisation
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 11,
                        color: AppColors.subtle,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          item.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),

                  // Temps / Date
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 11,
                        color: AppColors.subtle,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'Il y a un moment',
                        style: TextStyle(color: AppColors.muted, fontSize: 9.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Propriétaire / Utilisateur
                  Row(
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                          color: _coralLight,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'H',
                          style: TextStyle(
                            fontSize: 9,
                            color: _coral,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Expanded(
                        child: Text(
                          'Hanin Amara',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Image par défaut
  Widget _buildPhotoFallback() {
    return Container(
      width: double.infinity,
      height: 130,
      color: _coralLight,
      child: const Center(
        child: Icon(Icons.inventory_2_outlined, size: 32, color: _coral),
      ),
    );
  }
}

// ============================================================
// CONTENEUR AVEC BORDURE POINTILLÉE
// ============================================================

class DottedContainer extends StatelessWidget {
  final Widget child;

  const DottedContainer({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _DashedBorderPainter(), child: child);
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    const dashWidth = 6.0;
    const dashSpace = 4.0;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      const Radius.circular(14),
    );

    final path = Path()..addRRect(rrect);

    for (final metric in path.computeMetrics()) {
      double distance = 0;

      while (distance < metric.length) {
        final next = distance + dashWidth;

        canvas.drawPath(metric.extractPath(distance, next), paint);

        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
