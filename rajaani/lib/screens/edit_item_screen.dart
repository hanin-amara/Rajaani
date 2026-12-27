import 'dart:io';
import '../theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/items_service.dart';
import '../services/auth_service.dart' show ApiException;

const _coral = AppColors.primary;
const _coralLight = AppColors.primarySoft;
const _pageBg = AppColors.background;
const _fieldFill = AppColors.field;

const _categories = [
  'Électronique',
  'Bijoux',
  'Documents',
  'Vêtements',
  'Sacs',
  'Clés',
  'Autres',
];

enum _ItemStatus { perdu, trouve }

class EditItemScreen extends StatefulWidget {
  final Item item;
  const EditItemScreen({super.key, required this.item});

  @override
  State<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends State<EditItemScreen> {
  late _ItemStatus _status;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _colorController;
  late final TextEditingController _locationController;
  late String? _category;
  late DateTime _date;

  // Existing server-side photos, minus any the user marked for removal.
  late List<ItemPhoto> _existingPhotos;
  final Set<int> _removedPhotoIds = {};
  // New local photos to upload alongside the edit.
  final List<File> _newPhotos = [];

  bool _isSaving = false;
  bool _isDeleting = false;

  static const int _maxPhotos = 5;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _status = item.status == 'perdu' ? _ItemStatus.perdu : _ItemStatus.trouve;
    _titleController = TextEditingController(text: item.title);
    _descriptionController = TextEditingController(text: item.description);
    _colorController = TextEditingController(text: item.color);
    _locationController = TextEditingController(text: item.location);
    _category = item.category;
    _date = item.date;
    _existingPhotos = List.of(item.photos);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _colorController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  int get _totalPhotoCount => _existingPhotos.length + _newPhotos.length;

  Future<void> _pickPhotos() async {
    if (_totalPhotoCount >= _maxPhotos) {
      _showError('Maximum $_maxPhotos photos par annonce.');
      return;
    }
    final picked = await ImagePicker().pickMultiImage(
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked.isEmpty) return;

    final remaining = _maxPhotos - _totalPhotoCount;
    setState(() {
      _newPhotos.addAll(picked.take(remaining).map((x) => File(x.path)));
    });
  }

  void _removeExistingPhoto(ItemPhoto photo) {
    setState(() {
      _existingPhotos.remove(photo);
      _removedPhotoIds.add(photo.id);
    });
  }

  void _removeNewPhoto(int index) => setState(() => _newPhotos.removeAt(index));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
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
              onSurface: AppColors.ink,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _date = picked);
  }

  String get _formattedDate {
    return '${_date.day.toString().padLeft(2, '0')}/'
        '${_date.month.toString().padLeft(2, '0')}/${_date.year}';
  }

  Future<void> _handleSave() async {
    if (_titleController.text.trim().isEmpty) {
      _showError("Veuillez indiquer un titre pour l'objet.");
      return;
    }
    if (_category == null) {
      _showError('Veuillez sélectionner une catégorie.');
      return;
    }
    if (_locationController.text.trim().isEmpty) {
      _showError('Veuillez indiquer un lieu.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ItemsService.updateItem(
        itemId: widget.item.id,
        status: _status == _ItemStatus.perdu ? 'perdu' : 'trouve',
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        color: _colorController.text.trim(),
        location: _locationController.text.trim(),
        date: _date,
        newPhotos: _newPhotos,
        removePhotoIds: _removedPhotoIds.toList(),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handleDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette annonce ?'),
        content: const Text(
          'Cette action est définitive et ne peut pas être annulée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer', style: TextStyle(color: _coral)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      await ItemsService.deleteItem(widget.item.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 18),
              _buildStatusToggle(),
              const SizedBox(height: 18),
              _buildPhotoSection(),
              const SizedBox(height: 18),
              _buildLabeledField(
                'TITRE DE L\'OBJET',
                _titleController,
                hint: 'Ex: iPhone 14 Pro noir...',
              ),
              _buildLabeledField(
                'DESCRIPTION',
                _descriptionController,
                hint: 'Décrivez l\'objet...',
                maxLines: 3,
              ),
              _buildCategoryDropdown(),
              _buildLabeledField(
                'COULEUR DOMINANTE',
                _colorController,
                hint: 'Ex: Noir, Marron, Rose...',
              ),
              _buildLabeledField(
                'LIEU (TUNISIE)',
                _locationController,
                hint: 'Ex: Faculté des Sciences, Gafsa...',
                prefixIcon: Icons.location_on_outlined,
              ),
              _buildDateField(),
              const SizedBox(height: 8),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _handleSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _coral,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text(
                          'Enregistrer les modifications',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: _isDeleting ? null : _handleDelete,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: _coral),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isDeleting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: _coral,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text(
                          "Supprimer l'annonce",
                          style: TextStyle(
                            color: _coral,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 20, 20),
      decoration: BoxDecoration(
        color: _coral,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Text(
            'MODIFIER L\'ANNONCE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusToggle() {
    return Row(
      children: [
        Expanded(
          child: _buildStatusCard(
            status: _ItemStatus.perdu,
            icon: Icons.search_rounded,
            title: "J'ai perdu",
            subtitle: "un objet m'appartenant",
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusCard(
            status: _ItemStatus.trouve,
            icon: Icons.volunteer_activism_outlined,
            title: "J'ai trouvé",
            subtitle: "un objet à restituer",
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
    final isSelected = _status == status;
    return GestureDetector(
      onTap: () => setState(() => _status = status),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: isSelected ? _coralLight : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: isSelected ? Border.all(color: _coral, width: 1.2) : null,
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? _coral.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isSelected ? 10 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _coral.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: _coral, size: 19),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'PHOTOS DE L\'OBJET',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$_totalPhotoCount/$_maxPhotos',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 84,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final photo in _existingPhotos)
                  _buildPhotoThumb(
                    key: ValueKey('existing-${photo.id}'),
                    imageWidget: Image.network(
                      photo.imageUrl,
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                    ),
                    onRemove: () => _removeExistingPhoto(photo),
                  ),
                for (int i = 0; i < _newPhotos.length; i++)
                  _buildPhotoThumb(
                    key: ValueKey('new-$i'),
                    imageWidget: Image.file(
                      _newPhotos[i],
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                    ),
                    onRemove: () => _removeNewPhoto(i),
                  ),
                if (_totalPhotoCount < _maxPhotos)
                  GestureDetector(
                    onTap: _pickPhotos,
                    child: Container(
                      width: 84,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: _fieldFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.add, color: AppColors.subtle),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoThumb({
    required Key key,
    required Widget imageWidget,
    required VoidCallback onRemove,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: imageWidget,
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabeledField(
    String label,
    TextEditingController controller, {
    required String hint,
    IconData? prefixIcon,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            maxLines: maxLines,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: AppColors.subtle, fontSize: 13),
              prefixIcon: prefixIcon != null
                  ? Icon(prefixIcon, size: 18, color: AppColors.subtle)
                  : null,
              filled: true,
              fillColor: _fieldFill,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 14,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CATÉGORIE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: _fieldFill,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _category,
                isExpanded: true,
                hint: Text(
                  'Sélectionner une catégorie',
                  style: TextStyle(color: AppColors.subtle, fontSize: 13),
                ),
                icon: const Icon(Icons.keyboard_arrow_down),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (value) => setState(() => _category = value),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DATE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: _pickDate,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
              decoration: BoxDecoration(
                color: _fieldFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: AppColors.subtle,
                  ),
                  const SizedBox(width: 10),
                  Text(_formattedDate, style: const TextStyle(fontSize: 13.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
