import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/avatar.dart';
import '../../data/repositories/discover_repository.dart';
import '../auth/auth_controller.dart';
import 'edit_profile_controller.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final EditProfileController _controller;
  late final TextEditingController _name;
  late final TextEditingController _username;
  late String _gender;

  @override
  void initState() {
    super.initState();
    _controller = ensurePut<EditProfileController>(
      () => EditProfileController(
        Get.find<DiscoverRepository>(),
        Get.find<AuthController>(),
      ),
    );
    _name = TextEditingController(text: _controller.fullName);
    _username = TextEditingController(text: _controller.username);
    _gender = _controller.gender.isEmpty ? 'Male' : _controller.gender;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ok = await _controller.save(
      fullName: _name.text,
      username: _username.text,
      gender: _gender,
    );
    if (ok && mounted) Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: Get.back,
        ),
        title: const Text(
          'Edit profile',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          Obx(
            () => TextButton(
              onPressed: _controller.saving.value ? null : _save,
              child: _controller.saving.value
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save', style: TextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Center(
            child: Obx(() {
              final picked = _controller.imagePath.value;
              return GestureDetector(
                onTap: _controller.pickImage,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    if (picked.isNotEmpty)
                      ClipOval(
                        child: Image.file(
                          File(picked),
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Avatar(
                        imageUrl: _controller.currentImage,
                        size: 96,
                        name: _name.text.isEmpty ? 'You' : _name.text,
                        ring: true,
                      ),
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt, size: 14),
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Tap the photo to change it',
              style: TextStyle(
                fontSize: 10.5,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ),
          ),
          const SizedBox(height: 22),
          _FieldLabel('Full name'),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration('Full name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          _FieldLabel('Username'),
          TextField(
            controller: _username,
            decoration: _decoration('Username'),
          ),
          const SizedBox(height: 6),
          Text(
            'Usernames can only be changed once every 30 days.',
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ),
          const SizedBox(height: 16),
          _FieldLabel('Gender'),
          const SizedBox(height: 6),
          Row(
            children: ['Male', 'Female']
                .map(
                  (option) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _gender = option),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _gender == option
                              ? Colors.white
                              : AppColors.border(0.07),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          option,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _gender == option
                                ? Colors.black
                                : Colors.white70,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      fontSize: 12.5,
      color: Colors.white.withValues(alpha: 0.3),
    ),
    filled: true,
    fillColor: AppColors.card,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.white.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}
