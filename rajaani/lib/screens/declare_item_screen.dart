import 'dart:io';
import '../theme/app_theme.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'publish_success_screen.dart';
import '../services/items_service.dart';
import '../services/auth_service.dart' show ApiException;

const _coral = AppColors.primary;
const _coralLight = AppColors.primarySoft;
const _pageBg = AppColors.background;
const _fieldFill = AppColors.field;
const _textDark = AppColors.ink;
const _textGrey = AppColors.muted;

const _categories = [
  'Électronique',
  'Bijoux',
  'Documents',
  'Vêtements',
  'Sacs',
  'Clés',
  'Autres',
];

enum _ItemStatus {
  perdu,
  trouve,
}

class DeclareItemScreen extends StatefulWidget {
  const DeclareItemScreen({super.key});

  @override
  State<DeclareItemScreen> createState() =>
      _DeclareItemScreenState();
}

class _DeclareItemScreenState
    extends State<DeclareItemScreen> {
  // ===========================================================================
  // STATE
  // ===========================================================================

  _ItemStatus _status = _ItemStatus.perdu;

  final TextEditingController _titleController =
      TextEditingController();

  final TextEditingController _descriptionController =
      TextEditingController();

  final TextEditingController _colorController =
      TextEditingController();

  final TextEditingController _locationController =
      TextEditingController();

  String? _category;

  DateTime _date = DateTime.now();

  final List<File> _photos = [];

  bool _isPublishing = false;

  static const int _maxPhotos = 5;

  // ===========================================================================
  // DISPOSE
  // ===========================================================================

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _colorController.dispose();
    _locationController.dispose();

    super.dispose();
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  bool get _hasFormData {
    return _titleController.text.trim().isNotEmpty ||
        _descriptionController.text.trim().isNotEmpty ||
        _colorController.text.trim().isNotEmpty ||
        _locationController.text.trim().isNotEmpty ||
        _category != null ||
        _photos.isNotEmpty;
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _textDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  // ===========================================================================
  // PHOTOS
  // ===========================================================================

  Future<void> _pickPhotos() async {
    if (_photos.length >= _maxPhotos) {
      _showError(
        'Vous avez atteint la limite de $_maxPhotos photos.',
      );
      return;
    }

    try {
      final List<XFile> picked =
          await ImagePicker().pickMultiImage(
        maxWidth: 1200,
        imageQuality: 85,
      );

      if (picked.isEmpty) return;

      final int remaining =
          _maxPhotos - _photos.length;

      final List<XFile> toAdd =
          picked.take(remaining).toList();

      setState(() {
        _photos.addAll(
          toAdd.map(
            (image) => File(image.path),
          ),
        );
      });

      if (picked.length > toAdd.length) {
        _showError(
          'Vous pouvez ajouter seulement $_maxPhotos photos maximum.',
        );
      }
    } catch (_) {
      _showError(
        'Impossible d’accéder à vos photos.',
      );
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
    });
  }

  // ===========================================================================
  // DATE
  // ===========================================================================

  Future<void> _pickDate() async {
    final DateTime? picked =
        await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _coral,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _date = picked;
      });
    }
  }

  String get _formattedDate {
    return '${_date.day.toString().padLeft(2, '0')}/'
        '${_date.month.toString().padLeft(2, '0')}/'
        '${_date.year}';
  }

  // ===========================================================================
  // PUBLISH
  // ===========================================================================

  Future<void> _handlePublish() async {
    FocusScope.of(context).unfocus();

    if (_titleController.text.trim().isEmpty) {
      _showError(
        'Veuillez indiquer un titre pour l’objet.',
      );
      return;
    }

    if (_category == null) {
      _showError(
        'Veuillez sélectionner une catégorie.',
      );
      return;
    }

    if (_locationController.text.trim().isEmpty) {
      _showError(
        'Veuillez indiquer un lieu.',
      );
      return;
    }

    setState(() {
      _isPublishing = true;
    });

    try {
      await ItemsService.createItem(
        status: _status == _ItemStatus.perdu
            ? 'perdu'
            : 'trouve',
        title: _titleController.text.trim(),
        description:
            _descriptionController.text.trim(),
        category: _category!,
        color: _colorController.text.trim(),
        location: _locationController.text.trim(),
        date: _date,
        photos: _photos,
      );

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              const PublishSuccessScreen(),
        ),
      );
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError(
        'Une erreur est survenue. Veuillez réessayer.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  // ===========================================================================
  // BACK
  // ===========================================================================

  Future<bool> _handleBack() async {
    if (_isPublishing) {
      return false;
    }

    if (!_hasFormData) {
      return true;
    }

    final bool? shouldLeave =
        await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Quitter la déclaration ?',
            style: TextStyle(
              color: _textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'Les informations que vous avez saisies seront perdues.',
            style: TextStyle(
              color: _textGrey,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text(
                'Continuer',
                style: TextStyle(
                  color: _textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _coral,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Quitter'),
            ),
          ],
        );
      },
    );

    return shouldLeave ?? false;
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasFormData && !_isPublishing,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        final bool shouldLeave =
            await _handleBack();

        if (shouldLeave && mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: _pageBg,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),

              Expanded(
                child: SingleChildScrollView(
                  physics:
                      const BouncingScrollPhysics(),
                  padding:
                      const EdgeInsets.fromLTRB(
                    16,
                    16,
                    16,
                    30,
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      _buildIntro(),

                      const SizedBox(height: 20),

                      _buildSectionTitle(
                        'QUEL EST LE CAS ?',
                        'Choisissez le type de déclaration.',
                      ),

                      const SizedBox(height: 10),

                      _buildStatusToggle(),

                      const SizedBox(height: 22),

                      _buildSectionTitle(
                        'PHOTO DE L’OBJET',
                        'Une photo claire aide à retrouver l’objet plus facilement.',
                      ),

                      const SizedBox(height: 10),

                      _buildPhotoSection(),

                      const SizedBox(height: 22),

                      _buildSectionTitle(
                        'INFORMATIONS',
                        'Ajoutez les détails qui permettront d’identifier l’objet.',
                      ),

                      const SizedBox(height: 10),

                      _buildLabeledField(
                        label: 'TITRE',
                        controller: _titleController,
                        hint:
                            'Ex. : iPhone 14 Pro noir',
                        required: true,
                      ),

                      _buildLabeledField(
                        label: 'DESCRIPTION',
                        controller:
                            _descriptionController,
                        hint:
                            'Marque, modèle, détails particuliers...',
                        maxLines: 4,
                      ),

                      _buildCategoryDropdown(),

                      _buildLabeledField(
                        label: 'COULEUR DOMINANTE',
                        controller: _colorController,
                        hint:
                            'Ex. : Noir, Marron, Rose...',
                      ),

                      _buildLabeledField(
                        label: 'LIEU',
                        controller:
                            _locationController,
                        hint:
                            'Ex. : Faculté des Sciences, Gafsa...',
                        prefixIcon:
                            Icons.location_on_outlined,
                        required: true,
                      ),

                      _buildDateField(),

                      const SizedBox(height: 16),

                      _buildPublishButton(),

                      const SizedBox(height: 10),

                      _buildPrivacyHint(),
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

  // ===========================================================================
  // HEADER
  // ===========================================================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        10,
        8,
        16,
        8,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Material(
            color: AppColors.field,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () async {
                final bool shouldLeave =
                    await _handleBack();

                if (shouldLeave && mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const SizedBox(
                width: 42,
                height: 42,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _textDark,
                  size: 18,
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Déclarer un objet',
                  style: TextStyle(
                    color: _textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Aidez-nous à le retrouver',
                  style: TextStyle(
                    color: _textGrey,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // INTRO
  // ===========================================================================

  Widget _buildIntro() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _coralLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: _coral,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Quelques détails suffisent',
                  style: TextStyle(
                    color: _textDark,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Ajoutez une photo et les informations les plus précises possibles pour augmenter vos chances de retrouver l’objet.',
                  style: TextStyle(
                    color: _textGrey,
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SECTION TITLE
  // ===========================================================================

  Widget _buildSectionTitle(
    String title,
    String subtitle,
  ) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _textDark,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            color: _textGrey,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // STATUS
  // ===========================================================================

  Widget _buildStatusToggle() {
    return Row(
      children: [
        Expanded(
          child: _buildStatusCard(
            status: _ItemStatus.perdu,
            icon: Icons.search_rounded,
            title: 'J’ai perdu',
            subtitle:
                'Un objet qui m’appartient',
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: _buildStatusCard(
            status: _ItemStatus.trouve,
            icon:
                Icons.volunteer_activism_outlined,
            title: 'J’ai trouvé',
            subtitle:
                'Un objet à restituer',
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard({
    required _ItemStatus status,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final bool isSelected =
        _status == status;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _status = status;
        });
      },
      child: AnimatedContainer(
        duration:
            const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(
          12,
          14,
          12,
          14,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? _coralLight
              : Colors.white,
          borderRadius:
              BorderRadius.circular(17),
          border: Border.all(
            color: isSelected
                ? _coral
                : AppColors.line,
            width: isSelected ? 1.2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha:
                    isSelected ? 0.05 : 0.025,
              ),
              blurRadius:
                  isSelected ? 9 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white
                    : _fieldFill,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: _coral,
                size: 20,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textDark,
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow:
                        TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _textGrey,
                      fontSize: 9.8,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),

            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                color: _coral,
                size: 19,
              ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // PHOTO SECTION
  // ===========================================================================

  Widget _buildPhotoSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.line,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.025,
            ),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          // -------------------------------------------------------------------
          // PHOTO HEADER
          // -------------------------------------------------------------------

          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _coralLight,
                  borderRadius:
                      BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.photo_camera_outlined,
                  color: _coral,
                  size: 18,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Photos',
                      style: TextStyle(
                        color: _textDark,
                        fontSize: 13,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Jusqu’à 5 photos',
                      style: TextStyle(
                        color: _textGrey,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _photos.isNotEmpty
                      ? AppColors.successSoft
                      : _fieldFill,
                  borderRadius:
                      BorderRadius.circular(20),
                ),
                child: Text(
                  '${_photos.length}/$_maxPhotos',
                  style: TextStyle(
                    color: _photos.isNotEmpty
                        ? AppColors.success
                        : _textGrey,
                    fontSize: 9.5,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          // -------------------------------------------------------------------
          // UPLOAD AREA
          // -------------------------------------------------------------------

          const SizedBox(height: 12),

          GestureDetector(
            onTap: _pickPhotos,
            child: Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(
                vertical: 20,
                horizontal: 16,
              ),
              decoration: BoxDecoration(
                color: _fieldFill,
                borderRadius:
                    BorderRadius.circular(14),
                border: Border.all(
                  color:
                      AppColors.line,
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration:
                        const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_a_photo_outlined,
                      color: _coral,
                      size: 22,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Ajouter des photos',
                    style: TextStyle(
                      color: _textDark,
                      fontSize: 13,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 4),

                  const Text(
                    'Choisissez une ou plusieurs photos depuis votre galerie',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _textGrey,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // -------------------------------------------------------------------
          // PHOTO PREVIEWS
          // -------------------------------------------------------------------

          if (_photos.isNotEmpty) ...[
            const SizedBox(height: 12),

            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection:
                    Axis.horizontal,
                physics:
                    const BouncingScrollPhysics(),
                itemCount:
                    _photos.length +
                        (_photos.length <
                                _maxPhotos
                            ? 1
                            : 0),
                separatorBuilder: (_, _) =>
                    const SizedBox(width: 8),
                itemBuilder:
                    (context, index) {
                  if (index ==
                      _photos.length) {
                    return _buildAddPhotoTile();
                  }

                  return _buildPhotoTile(index);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // PHOTO TILE
  // ===========================================================================

  Widget _buildPhotoTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius:
              BorderRadius.circular(13),
          child: Image.file(
            _photos[index],
            width: 82,
            height: 82,
            fit: BoxFit.cover,
          ),
        ),

        Positioned(
          top: 5,
          right: 5,
          child: GestureDetector(
            onTap: () =>
                _removePhoto(index),
            child: Container(
              width: 22,
              height: 22,
              decoration:
                  const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                color: Colors.white,
                size: 14,
              ),
            ),
          ),
        ),

        if (index == 0)
          Positioned(
            left: 5,
            bottom: 5,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius:
                    BorderRadius.circular(6),
              ),
              child: const Text(
                'Principale',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ===========================================================================
  // ADD PHOTO TILE
  // ===========================================================================

  Widget _buildAddPhotoTile() {
    return GestureDetector(
      onTap: _pickPhotos,
      child: Container(
        width: 82,
        height: 82,
        decoration: BoxDecoration(
          color: _fieldFill,
          borderRadius:
              BorderRadius.circular(13),
          border: Border.all(
            color:
                AppColors.line,
          ),
        ),
        child: const Icon(
          Icons.add_rounded,
          color: _textGrey,
          size: 25,
        ),
      ),
    );
  }

  // ===========================================================================
  // TEXT FIELD
  // ===========================================================================

  Widget _buildLabeledField({
    required String label,
    required TextEditingController
        controller,
    required String hint,
    IconData? prefixIcon,
    int maxLines = 1,
    bool required = false,
  }) {
    return Padding(
      padding:
          const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _textDark,
                  fontSize: 10.5,
                  fontWeight:
                      FontWeight.w800,
                  letterSpacing: 0.25,
                ),
              ),

              if (required) ...[
                const SizedBox(width: 4),
                const Text(
                  '*',
                  style: TextStyle(
                    color: _coral,
                    fontSize: 12,
                    fontWeight:
                        FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 6),

          TextField(
            controller: controller,
            maxLines: maxLines,
            textCapitalization:
                TextCapitalization.sentences,
            style: const TextStyle(
              color: _textDark,
              fontSize: 13,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                color: AppColors.subtle,
                fontSize: 12.5,
              ),
              prefixIcon:
                  prefixIcon != null
                      ? Icon(
                          prefixIcon,
                          size: 18,
                          color: _textGrey,
                        )
                      : null,
              filled: true,
              fillColor: _fieldFill,
              contentPadding:
                  const EdgeInsets.symmetric(
                vertical: 14,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius:
                    BorderRadius.circular(13),
                borderSide: BorderSide.none,
              ),
              enabledBorder:
                  OutlineInputBorder(
                borderRadius:
                    BorderRadius.circular(13),
                borderSide: BorderSide.none,
              ),
              focusedBorder:
                  OutlineInputBorder(
                borderRadius:
                    BorderRadius.circular(13),
                borderSide:
                    const BorderSide(
                  color: _coral,
                  width: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // CATEGORY
  // ===========================================================================

  Widget _buildCategoryDropdown() {
    return Padding(
      padding:
          const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'CATÉGORIE',
                style: TextStyle(
                  color: _textDark,
                  fontSize: 10.5,
                  fontWeight:
                      FontWeight.w800,
                  letterSpacing: 0.25,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '*',
                style: TextStyle(
                  color: _coral,
                  fontSize: 12,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Container(
            decoration: BoxDecoration(
              color: _fieldFill,
              borderRadius:
                  BorderRadius.circular(13),
            ),
            padding:
                const EdgeInsets.symmetric(
              horizontal: 14,
            ),
            child:
                DropdownButtonHideUnderline(
              child:
                  DropdownButton<String>(
                value: _category,
                isExpanded: true,
                hint: const Text(
                  'Sélectionner une catégorie',
                  style: TextStyle(
                    color:
                        AppColors.subtle,
                    fontSize: 12.5,
                  ),
                ),
                icon: const Icon(
                  Icons
                      .keyboard_arrow_down_rounded,
                  color: _textGrey,
                ),
                borderRadius:
                    BorderRadius.circular(14),
                items: _categories
                    .map(
                      (category) {
                        return DropdownMenuItem<
                            String>(
                          value: category,
                          child: Text(
                            category,
                            style:
                                const TextStyle(
                              color: _textDark,
                              fontSize: 13,
                            ),
                          ),
                        );
                      },
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _category = value;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // DATE
  // ===========================================================================

  Widget _buildDateField() {
    return Padding(
      padding:
          const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Text(
            'DATE',
            style: TextStyle(
              color: _textDark,
              fontSize: 10.5,
              fontWeight:
                  FontWeight.w800,
              letterSpacing: 0.25,
            ),
          ),

          const SizedBox(height: 6),

          GestureDetector(
            onTap: _pickDate,
            child: Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(
                vertical: 13,
                horizontal: 14,
              ),
              decoration: BoxDecoration(
                color: _fieldFill,
                borderRadius:
                    BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration:
                        const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons
                          .calendar_today_outlined,
                      size: 15,
                      color: _coral,
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Date de l’événement',
                          style: TextStyle(
                            color: _textGrey,
                            fontSize: 9.5,
                          ),
                        ),

                        const SizedBox(height: 2),

                        Text(
                          _formattedDate,
                          style:
                              const TextStyle(
                            color: _textDark,
                            fontSize: 13,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Icon(
                    Icons
                        .chevron_right_rounded,
                    color: _textGrey,
                    size: 21,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PUBLISH BUTTON
  // ===========================================================================

  Widget _buildPublishButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed:
            _isPublishing
                ? null
                : _handlePublish,
        style: ElevatedButton.styleFrom(
          backgroundColor: _coral,
          disabledBackgroundColor:
              _coral.withValues(
            alpha: 0.55,
          ),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(15),
          ),
        ),
        child: _isPublishing
            ? const Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 21,
                    height: 21,
                    child:
                        CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.3,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Publication...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                ],
              )
            : const Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.publish_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  SizedBox(width: 9),
                  Text(
                    'Publier l’annonce',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // ===========================================================================
  // PRIVACY
  // ===========================================================================

  Widget _buildPrivacyHint() {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.lock_outline_rounded,
          color: _textGrey,
          size: 13,
        ),

        const SizedBox(width: 5),

        Flexible(
          child: Text(
            'Vos informations sont utilisées uniquement pour faciliter la restitution.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textGrey,
              fontSize: 9.5,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
