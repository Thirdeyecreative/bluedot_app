import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/tutorials/tutorial_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/onboarding_scaffold.dart';

class CompleteProfilePage extends ConsumerStatefulWidget {
  const CompleteProfilePage({super.key});

  @override
  ConsumerState<CompleteProfilePage> createState() =>
      _CompleteProfilePageState();
}

class _CompleteProfilePageState extends ConsumerState<CompleteProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isSubmitting = false;
  bool _isPickingPhoto = false;
  String? _photoName;
  Uint8List? _preview;

  Future<void> _pickPhoto() async {
    setState(() => _isPickingPhoto = true);
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (photo == null) return;

      final cropped = await ImageCropper().cropImage(
        sourcePath: photo.path,
        maxWidth: 512,
        maxHeight: 512,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 85,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Avatar',
            toolbarColor: AppColors.primaryBlue,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
          ),
          IOSUiSettings(
            title: 'Crop Avatar',
            aspectRatioLockEnabled: true,
          ),
        ],
      );
      if (cropped == null) return;

      final bytes = await cropped.readAsBytes();
      if (!mounted) return;
      final fileName = cropped.path.split(RegExp(r'[/\\]')).last;
      setState(() {
        _photoName = fileName.isNotEmpty ? fileName : photo.name;
        _preview = bytes;
      });
    } catch (_) {
      if (mounted) _showError('Could not open your photo. Please try again.');
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  void _clearPhoto() {
    setState(() {
      _photoName = null;
      _preview = null;
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.errorRed),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return; // ← Debounce guard
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final pendingUserId = ref.read(currentUserProvider)?.id ?? '';
    final tutorialService = ref.read(tutorialServiceProvider);
    if (pendingUserId.isNotEmpty) {
      // Mark eligible before updateProfile triggers router.refresh().
      await tutorialService.markEligibleForFirstTimeOnboarding(pendingUserId);
    }

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .updateProfile(
            fullName: _nameController.text.trim(),
            email: _emailController.text.trim(),
            city: '',
            avatarBytes: _preview,
            avatarName: _photoName,
          );

      final authState = ref.read(authNotifierProvider);
      if (authState.hasError) {
        if (pendingUserId.isNotEmpty) {
          await tutorialService.clearPendingOnboarding(pendingUserId);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(authState.error.toString()),
              backgroundColor: AppColors.errorRed,
            ),
          );
        }
      }
      // On success: currentUserProvider is updated by the notifier,
      // which triggers router.refresh(), which sees fullName is now set
      // and redirects to /onboarding (for newly registered users) or /home.
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      title: 'Complete Your Profile',
      description:
          'Add your name and email to finish setting up your account. Profile photo is optional.',
      icon: Icons.person_add_alt_1_outlined,
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton(
                onPressed: _isSubmitting || _isPickingPhoto ? null : _pickPhoto,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  backgroundColor: AppColors.softBluePill,
                  side: const BorderSide(color: AppColors.borderLight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: Colors.white,
                      foregroundImage: _preview == null
                          ? null
                          : MemoryImage(_preview!),
                      child: const Icon(
                        Icons.add_a_photo_outlined,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _preview == null
                            ? 'Add profile photo (optional)'
                            : 'Change profile photo',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (_preview != null)
                      IconButton(
                        tooltip: 'Remove photo',
                        onPressed: _isSubmitting || _isPickingPhoto
                            ? null
                            : _clearPhoto,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      )
                    else
                      const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your full name';
                  }
                  if (value.trim().length < 2) {
                    return 'Name must be at least 2 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!RegExp(
                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                  ).hasMatch(value.trim())) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              OnboardingButton(
                label: 'Continue',
                onPressed: _isPickingPhoto ? null : _submit,
                busy: _isSubmitting,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
