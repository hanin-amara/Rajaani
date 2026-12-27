import 'main_shell.dart';
import 'dart:io';
import '../theme/app_theme.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/profile_service.dart';
import '../services/auth_service.dart' show ApiException;
import 'success_screen.dart';

const _coral = AppColors.primary;
const _coralLight = AppColors.primarySoft;
const _fieldFill = AppColors.field;
const _pageBg = AppColors.background;
const _avatarBg = AppColors.primarySoft;
const _textDark = AppColors.ink;
const _textGrey = AppColors.muted;
const _border = AppColors.line;

// Tunisia's 24 governorates
const _governorates = [
  'Ariana',
  'Béja',
  'Ben Arous',
  'Bizerte',
  'Gabès',
  'Gafsa',
  'Jendouba',
  'Kairouan',
  'Kasserine',
  'Kébili',
  'Le Kef',
  'Mahdia',
  'La Manouba',
  'Médenine',
  'Monastir',
  'Nabeul',
  'Sfax',
  'Sidi Bouzid',
  'Siliana',
  'Sousse',
  'Tataouine',
  'Tozeur',
  'Tunis',
  'Zaghouan',
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();

  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _governorate;
  String? _existingPhotoUrl;
  File? _pickedPhoto;

  bool _isLoading = true;
  bool _isSaving = false;

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _phoneController.dispose();

    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ============================================================
  // LOAD PROFILE
  // ============================================================

  Future<void> _loadProfile() async {
    try {
      final profile = await ProfileService.getProfile();

      if (!mounted) return;

      setState(() {
        _nameController.text = profile.fullName;
        _emailController.text = profile.email;
        _addressController.text = profile.address;
        _phoneController.text = profile.phoneNumber;

        _governorate = profile.governorate.isNotEmpty
            ? profile.governorate
            : null;

        _existingPhotoUrl = profile.photoUrl;
      });
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Impossible de charger votre profil.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.danger,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ============================================================
  // PICK PHOTO
  // ============================================================

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );

    if (picked != null && mounted) {
      setState(() {
        _pickedPhoto = File(picked.path);
      });
    }
  }

  // ============================================================
  // SAVE PROFILE
  // ============================================================

  Future<void> _handleSave() async {
    if (_isSaving) return;

    final wantsPasswordChange =
        _oldPasswordController.text.isNotEmpty ||
        _newPasswordController.text.isNotEmpty ||
        _confirmPasswordController.text.isNotEmpty;

    // ----------------------------------------------------------
    // PASSWORD VALIDATION
    // ----------------------------------------------------------

    if (wantsPasswordChange) {
      if (_oldPasswordController.text.isEmpty ||
          _newPasswordController.text.isEmpty ||
          _confirmPasswordController.text.isEmpty) {
        _showError(
          'Veuillez remplir les 3 champs de mot de passe, '
          'ou les laisser tous vides.',
        );
        return;
      }

      if (_newPasswordController.text != _confirmPasswordController.text) {
        _showError('Les mots de passe ne correspondent pas.');
        return;
      }

      if (_newPasswordController.text.length < 8) {
        _showError(
          'Le nouveau mot de passe doit contenir '
          'au moins 8 caractères.',
        );
        return;
      }
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // --------------------------------------------------------
      // 1. UPDATE PROFILE
      // --------------------------------------------------------

      await ProfileService.updateProfile(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        governorate: _governorate ?? '',
        photo: _pickedPhoto,
      );

      // --------------------------------------------------------
      // 2. CHANGE PASSWORD
      // --------------------------------------------------------

      if (wantsPasswordChange) {
        await ProfileService.changePassword(
          oldPassword: _oldPasswordController.text,
          newPassword: _newPasswordController.text,
          confirmPassword: _confirmPasswordController.text,
        );

        _oldPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
      }

      if (!mounted) return;

      // --------------------------------------------------------
      // 3. SUCCESS SCREEN
      // --------------------------------------------------------

      await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SuccessScreen()),
      );

      if (!mounted) return;

      await _loadProfile();
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Une erreur est survenue. Veuillez réessayer.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,

      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: _coral,
                  strokeWidth: 2.5,
                ),
              )
            : Column(
                children: [
                  _buildTopBar(),

                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildProfileHeader(),

                          const SizedBox(height: 24),

                          // PERSONAL INFORMATION
                          _buildPersonalSection(),

                          const SizedBox(height: 18),

                          // SECURITY
                          _buildSecuritySection(),

                          const SizedBox(height: 22),

                          // SAVE
                          _buildSaveButton(),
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
  return Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(
        left: 4,
        top: 4,
      ),
      child: IconButton(
        onPressed: () => MainShell.goTo(0),
        splashRadius: 22,
        icon: const Icon(
          Icons.arrow_back_ios_new,
          color: _textDark,
          size: 20,
        ),
      ),
    ),
  );
}

  // ============================================================
  // PROFILE HEADER
  // ============================================================

  Widget _buildProfileHeader() {
    ImageProvider? backgroundImage;

    if (_pickedPhoto != null) {
      backgroundImage = FileImage(_pickedPhoto!);
    } else if (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty) {
      backgroundImage = NetworkImage(_existingPhotoUrl!);
    }

    return Column(
      children: [
        GestureDetector(
          onTap: _pickPhoto,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 104,
                height: 104,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _coral.withValues(alpha: 0.18), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  backgroundColor: _avatarBg,
                  backgroundImage: backgroundImage,
                  child: backgroundImage == null
                      ? const Icon(Icons.person, size: 48, color: _coral)
                      : null,
                ),
              ),

              Positioned(
                right: 0,
                bottom: 3,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _coral,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        Text(
          _nameController.text.isEmpty ? 'Votre profil' : _nameController.text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _textDark,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          'Appuyez sur la photo pour la modifier',
          style: TextStyle(color: AppColors.muted, fontSize: 11.5),
        ),
      ],
    );
  }

  // ============================================================
  // PERSONAL SECTION
  // ============================================================

  Widget _buildPersonalSection() {
    return _buildSectionCard(
      icon: Icons.person_outline,
      title: 'Informations personnelles',
      subtitle: 'Vos informations de contact',
      child: Column(
        children: [
          _buildLabeledField(
            label: "Nom d'utilisateur",
            controller: _nameController,
            icon: Icons.person_outline,
          ),

          _buildLabeledField(
            label: 'Adresse email',
            controller: _emailController,
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
          ),

          _buildLabeledField(
            label: 'Adresse',
            controller: _addressController,
            icon: Icons.home_outlined,
          ),

          _buildGovernorateDropdown(),

          _buildLabeledField(
            label: 'Numéro de téléphone',
            controller: _phoneController,
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            isLast: true,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SECURITY SECTION
  // ============================================================

  Widget _buildSecuritySection() {
    return _buildSectionCard(
      icon: Icons.lock_outline,
      title: 'Sécurité',
      subtitle: 'Modifiez votre mot de passe',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: _coralLight,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: _coral, size: 17),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Laissez les champs vides si vous '
                    'ne souhaitez pas changer votre mot de passe.',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          _buildPasswordField(
            'Ancien mot de passe',
            _oldPasswordController,
            _obscureOld,
            () {
              setState(() {
                _obscureOld = !_obscureOld;
              });
            },
          ),

          _buildPasswordField(
            'Nouveau mot de passe',
            _newPasswordController,
            _obscureNew,
            () {
              setState(() {
                _obscureNew = !_obscureNew;
              });
            },
          ),

          _buildPasswordField(
            'Confirmer le nouveau mot de passe',
            _confirmPasswordController,
            _obscureConfirm,
            () {
              setState(() {
                _obscureConfirm = !_obscureConfirm;
              });
            },
            isLast: true,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SECTION CARD
  // ============================================================

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 16, 15, 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _coralLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: _coral, size: 19),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _textDark,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: AppColors.subtle, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          child,
        ],
      ),
    );
  }

  // ============================================================
  // NORMAL FIELD
  // ============================================================

  Widget _buildLabeledField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _textGrey,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 6),

          Container(
            decoration: BoxDecoration(
              color: _fieldFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              decoration: InputDecoration(
                prefixIcon: Icon(icon, color: AppColors.subtle, size: 19),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 13,
                  horizontal: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // GOVERNORATE
  // ============================================================

  Widget _buildGovernorateDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Gouvernorat',
            style: TextStyle(
              color: _textGrey,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 6),

          Container(
            height: 50,
            decoration: BoxDecoration(
              color: _fieldFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _governorate,
                isExpanded: true,
                hint: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: AppColors.subtle,
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    const Text(
                      'Sélectionner',
                      style: TextStyle(color: _textGrey, fontSize: 13),
                    ),
                  ],
                ),
                icon: Icon(Icons.keyboard_arrow_down, color: AppColors.muted),
                items: _governorates
                    .map(
                      (governorate) => DropdownMenuItem<String>(
                        value: governorate,
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              color: AppColors.subtle,
                              size: 18,
                            ),
                            const SizedBox(width: 9),
                            Text(
                              governorate,
                              style: const TextStyle(
                                fontSize: 13,
                                color: _textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _governorate = value;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PASSWORD FIELD
  // ============================================================

  Widget _buildPasswordField(
    String label,
    TextEditingController controller,
    bool obscure,
    VoidCallback onToggle, {
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _textGrey,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 6),

          Container(
            decoration: BoxDecoration(
              color: _fieldFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: TextField(
              controller: controller,
              obscureText: obscure,
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.lock_outline,
                  color: AppColors.subtle,
                  size: 19,
                ),

                suffixIcon: IconButton(
                  onPressed: onToggle,
                  splashRadius: 20,
                  icon: Icon(
                    obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.subtle,
                    size: 19,
                  ),
                ),

                border: InputBorder.none,

                contentPadding: const EdgeInsets.symmetric(
                  vertical: 13,
                  horizontal: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SAVE BUTTON
  // ============================================================

  Widget _buildSaveButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _handleSave,
        style: ElevatedButton.styleFrom(
          backgroundColor: _coral,
          disabledBackgroundColor: _coral.withValues(alpha: 0.65),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          shadowColor: _coral.withValues(alpha: 0.25),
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
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_rounded, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Enregistrer les modifications',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
