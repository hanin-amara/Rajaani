import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:share_plus/share_plus.dart';

import '../services/items_service.dart';
import '../services/messaging_service.dart';
import '../services/auth_service.dart' show ApiException;
import './chat_screen.dart';

const _coral = AppColors.primary;
const _coralLight = AppColors.primarySoft;
const _fieldFill = AppColors.field;
const _green = AppColors.success;

class ItemDetailScreen extends StatefulWidget {
  final Item item;

  const ItemDetailScreen({super.key, required this.item});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _pageController = PageController();

  int _currentPhotoIndex = 0;
  bool _isContacting = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ============================================================
  // CONTACT OWNER
  // ============================================================

  Future<void> _handleContact() async {
    final owner = widget.item.owner;

    if (owner == null || _isContacting) return;

    setState(() {
      _isContacting = true;
    });

    try {
      final conversationId = await MessagingService.startConversation(
        recipientId: owner.id,
        itemTitle: widget.item.title,
      );

      if (!mounted) return;

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: conversationId,
            contactName: owner.fullName,
            itemTitle: widget.item.title,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), behavior: SnackBarBehavior.floating),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Une erreur est survenue. Veuillez réessayer.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isContacting = false;
        });
      }
    }
  }

  // ============================================================
  // SHARE
  // ============================================================

  Future<void> _shareItem() async {
    final item = widget.item;

    await Share.share(
      '🔎 ${item.title}\n\n'
      '${item.statusDisplay}\n'
      '📍 ${item.location}\n\n'
      '${item.description.isNotEmpty ? item.description : "Aucune description disponible."}\n\n'
      'Partagé depuis Rajja3ni',
    );
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isLost = item.status == 'perdu';

    return Scaffold(
      backgroundColor: AppColors.background,

      // ----------------------------------------------------------
      // STICKY CONTACT BUTTON
      // ----------------------------------------------------------
      bottomNavigationBar: _buildBottomBar(item),

      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --------------------------------------------------
              // IMAGE CAROUSEL
              // --------------------------------------------------
              _buildPhotoCarousel(item, isLost),

              const SizedBox(height: 20),

              // --------------------------------------------------
              // TITLE
              // --------------------------------------------------
              Text(item.title, style: AppTheme.display(size: 27, height: 1.15)),

              const SizedBox(height: 10),

              // --------------------------------------------------
              // META
              // --------------------------------------------------
              _buildMetaRow(item),

              const SizedBox(height: 20),

              // --------------------------------------------------
              // BASIC INFORMATION
              // --------------------------------------------------
              _buildSectionTitle('Détails', Icons.info_outline),

              const SizedBox(height: 10),

              _buildInfoGrid(item),

              const SizedBox(height: 20),

              // --------------------------------------------------
              // DESCRIPTION
              // --------------------------------------------------
              _buildDescriptionCard(item),

              const SizedBox(height: 20),

              // --------------------------------------------------
              if (item.similarity != null) ...[
                _buildSimilarityCard(item.similarity!),
                const SizedBox(height: 20),
              ],

              // --------------------------------------------------
              // OWNER
              // --------------------------------------------------
              if (item.owner?.fullName.isNotEmpty == true) ...[
                _buildOwnerCard(item),
                const SizedBox(height: 16),
              ],

              // --------------------------------------------------
              // SAFETY
              // --------------------------------------------------
              _buildSafetyCard(),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PHOTO CAROUSEL
  // ============================================================

  Widget _buildPhotoCarousel(Item item, bool isLost) {
    final hasPhotos = item.photos.isNotEmpty;
    final statusColor = item.isResolved
        ? AppColors.success
        : (isLost ? _coral : _green);
    final statusLabel = item.isResolved ? 'Restitué' : item.statusDisplay;

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: SizedBox(
            height: 300,
            width: double.infinity,
            child: hasPhotos
                ? PageView.builder(
                    controller: _pageController,
                    itemCount: item.photos.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentPhotoIndex = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      return Container(
                        color: AppColors.field,
                        width: double.infinity,
                        height: double.infinity,
                        child: Image.network(
                          item.photos[index].imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          errorBuilder: (context, error, stackTrace) {
                            return _buildPhotoFallback();
                          },
                        ),
                      );
                    },
                  )
                : _buildPhotoFallback(),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 100,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),

        Positioned(
          top: 12,
          left: 10,
          child: _circleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Retour',
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ),

        Positioned(
          top: 12,
          right: 10,
          child: _circleButton(
            icon: Icons.share_outlined,
            tooltip: 'Partager',
            onPressed: _shareItem,
          ),
        ),

        Positioned(
          left: 16,
          bottom: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.isResolved
                      ? Icons.check_circle_rounded
                      : (isLost ? Icons.search : Icons.check_circle_outline),
                  size: 15,
                  color: Colors.white,
                ),
                const SizedBox(width: 6),
                Text(
                  statusLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),

        if (item.photos.length > 1)
          Positioned(
            right: 16,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.photo_library_outlined,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${_currentPhotoIndex + 1}/${item.photos.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // CIRCLE BUTTON
  // ============================================================

  Widget _circleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color iconColor = AppColors.ink,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PHOTO FALLBACK
  // ============================================================

  Widget _buildPhotoFallback() {
    return Container(
      color: _fieldFill,
      child: const Center(
        child: Icon(Icons.inventory_2_outlined, size: 64, color: _coral),
      ),
    );
  }

  // ============================================================
  // META ROW
  // ============================================================

  Widget _buildMetaRow(Item item) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.access_time_outlined, size: 15, color: AppColors.subtle),
            const SizedBox(width: 5),
            Text(
              formatRelativeTime(item.createdAt),
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
          ],
        ),

        Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.subtle,
            shape: BoxShape.circle,
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: _coralLight,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.category_outlined, size: 13, color: _coral),
              const SizedBox(width: 5),
              Text(
                item.category,
                style: const TextStyle(
                  color: _coral,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: _coralLight,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: _coral, size: 17),
        ),
        const SizedBox(width: 9),
        Text(title, style: AppTheme.display(size: 16)),
      ],
    );
  }

  // ============================================================
  // INFORMATION GRID
  // ============================================================

  Widget _buildInfoGrid(Item item) {
    final date =
        '${item.date.day.toString().padLeft(2, '0')}/'
        '${item.date.month.toString().padLeft(2, '0')}/'
        '${item.date.year}';
    final details = <(IconData, String, String)>[
      (Icons.calendar_today_outlined, 'Date', date),
      if (item.location.isNotEmpty)
        (Icons.location_on_outlined, 'Lieu', item.location),
      if (item.color.isNotEmpty)
        (Icons.palette_outlined, 'Couleur', item.color),
    ];

    return _whiteCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var index = 0; index < details.length; index++) ...[
            if (index > 0) const Divider(height: 1, indent: 58, endIndent: 16),
            _buildDetailRow(
              icon: details[index].$1,
              label: details[index].$2,
              value: details[index].$3,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _coralLight,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, size: 17, color: _coral),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DESCRIPTION
  // ============================================================

  Widget _buildDescriptionCard(Item item) {
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.description_outlined, size: 18, color: _coral),
              const SizedBox(width: 8),
              const Text(
                'Description',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            item.description.isNotEmpty
                ? item.description
                : 'Aucune description fournie.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimilarityCard(double similarity) {
    final percent = (similarity * 100).round();
    return _whiteCard(
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _coralLight,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: _coral),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Correspondance photo',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          Text('$percent %', style: AppTheme.display(size: 20, color: _coral)),
        ],
      ),
    );
  }

  // ============================================================
  // OWNER CARD
  // ============================================================

  Widget _buildOwnerCard(Item item) {
    final ownerName = item.owner?.fullName;
    if (ownerName == null || ownerName.isEmpty) {
      return const SizedBox.shrink();
    }

    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Annonceur',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              // AVATAR
              CircleAvatar(
                radius: 25,
                backgroundColor: _coralLight,
                child: Text(
                  ownerName.isNotEmpty ? ownerName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: _coral,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),

              const SizedBox(width: 11),

              // NAME
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ownerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SAFETY CARD
  // ============================================================

  Widget _buildSafetyCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.ink.withValues(alpha: 0.04)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.shield_outlined,
              size: 18,
              color: AppColors.muted,
            ),
          ),

          const SizedBox(width: 10),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Conseil de sécurité',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),

                SizedBox(height: 4),

                Text(
                  'Ne partagez jamais vos informations '
                  'personnelles ou financières avec un autre utilisateur.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // WHITE CARD HELPER
  // ============================================================

  Widget _whiteCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(15),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.ink.withValues(alpha: 0.035)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  // ============================================================
  // BOTTOM BAR
  // ============================================================

  Widget _buildBottomBar(Item item) {
    final canContact = item.owner != null && !item.isResolved;
    final buttonLabel = item.isResolved
        ? 'Objet restitué'
        : item.owner == null
        ? 'Annonceur indisponible'
        : 'Contacter l’annonceur';
    final buttonColor = item.isResolved
        ? AppColors.success
        : canContact
        ? Colors.white
        : AppColors.muted;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          width: double.infinity,
          child: ElevatedButton(
            onPressed: (!canContact || _isContacting) ? null : _handleContact,
            style: ElevatedButton.styleFrom(
              backgroundColor: _coral,
              disabledBackgroundColor: item.isResolved
                  ? AppColors.successSoft
                  : AppColors.line,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            child: _isContacting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        item.isResolved
                            ? Icons.check_circle_outline_rounded
                            : canContact
                            ? Icons.chat_bubble_outline_rounded
                            : Icons.person_off_outlined,
                        color: buttonColor,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        buttonLabel,
                        style: TextStyle(
                          color: buttonColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
