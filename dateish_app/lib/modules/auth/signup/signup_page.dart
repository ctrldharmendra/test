import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/google_logo.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/app_toast.dart';
import '../../../core/widgets/server_address_button.dart';
import '../../../routes/app_routes.dart';
import '../auth_controller.dart';
import 'signup_controller.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final SignupController _signup = Get.find<SignupController>();

  final TextEditingController _username = TextEditingController();
  final TextEditingController _fullname = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _locationSearch = TextEditingController();

  bool _showPassword = false;

  @override
  void dispose() {
    _username.dispose();
    _fullname.dispose();
    _email.dispose();
    _password.dispose();
    _locationSearch.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final error = _signup.validateStepOne(
      username: _username.text,
      fullname: _fullname.text,
      email: _email.text,
      password: _password.text,
    );
    if (error != null) {
      AppToast.error(error);
      return;
    }
    _signup.step.value = 2;
  }

  Future<void> _createAccount() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await _signup.submit(
      email: _email.text,
      password: _password.text,
      fullname: _fullname.text,
      username: _username.text,
    );
    if (ok) {
      Get.offAllNamed(AppRoutes.login);
    }
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _signup.dob.value ?? DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(1940),
      lastDate: now,
      helpText: 'Date of birth',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.blue),
        ),
        child: child!,
      ),
    );
    if (picked != null) _signup.dob.value = picked;
  }

  Future<void> _getLocation() async {
    final error = await _signup.useCurrentLocation();
    if (error == null || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFFEFF6FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.my_location,
                color: AppColors.blue,
                size: 22,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Turn on your location',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              _getLocation();
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: AppColors.lightBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF1E293B),
        title: const Text(
          'Create your account',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          child: Obx(() {
            return Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final result =
                          await Get.find<AuthController>().signInWithGoogle();
                      if (result != null && result.isNewUser && mounted) {
                        Get.toNamed(
                          AppRoutes.googleComplete,
                          arguments: {
                            'pendingSignupToken': result.pendingSignupToken,
                            'prefill': result.prefill,
                          },
                        );
                      }
                    },
                    icon: const GoogleLogo(size: 14),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF334155),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    label: const Text('Continue with Google'),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Divider(color: Color(0xFFE2E8F0), height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'OR',
                        style: TextStyle(
                          color: Colors.black.withValues(alpha: 0.45),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: Color(0xFFE2E8F0), height: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Progress
                      Row(
                        children: [
                          Expanded(child: _progressBar(_signup.step.value >= 1)),
                          const SizedBox(width: 8),
                          Expanded(child: _progressBar(_signup.step.value >= 2)),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (_signup.step.value == 1) _buildStepOne() else _buildStepTwo(),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const ServerAddressButton(light: true),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _progressBar(bool active) => Container(
        height: 6,
        decoration: BoxDecoration(
          color: active ? AppColors.blue : const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(99),
        ),
      );

  // ------------------------------------------------------------- step one ---

  Widget _buildStepOne() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Profile image
        Center(
          child: Column(
            children: [
              const Text(
                'Profile image',
                style: TextStyle(fontSize: 13, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _signup.pickProfileImage,
                child: Stack(
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF1F5F9),
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: const [
                          BoxShadow(color: Color(0x14000000), blurRadius: 10),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Obx(() {
                        final file = _signup.profileImage.value;
                        if (file == null) {
                          return const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.person_outline,
                                color: Color(0xFF94A3B8),
                                size: 30,
                              ),
                              Text(
                                'Add photo',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          );
                        }
                        return Image.file(
                          File(file.path),
                          fit: BoxFit.cover,
                          width: 112,
                          height: 112,
                        );
                      }),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                        child: const Icon(
                          Icons.photo_camera_outlined,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap to upload your profile photo',
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Username
        Obx(
          () => _LightField(
            label: 'Username',
            hint: 'Enter username',
            controller: _username,
            helper: _signup.usernameCheck.value == FieldCheck.checking
                ? 'Checking...'
                : _signup.usernameCheck.value == FieldCheck.taken
                    ? 'Username is taken.'
                    : _signup.usernameCheck.value == FieldCheck.available
                        ? 'Username is available.'
                        : null,
            helperColor: _signup.usernameCheck.value == FieldCheck.taken
                ? Colors.red
                : _signup.usernameCheck.value == FieldCheck.available
                    ? Colors.green
                    : AppColors.blue,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
            ],
            onChanged: _signup.onUsernameChanged,
          ),
        ),
        const SizedBox(height: 14),

        // Full name
        _LightField(
          label: 'Full name',
          hint: 'Enter your full name',
          controller: _fullname,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z ]')),
          ],
        ),
        const SizedBox(height: 14),

        // Email
        Obx(
          () => _LightField(
            label: 'Email',
            hint: 'you@example.com',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            helper: _signup.emailCheck.value == FieldCheck.checking
                ? 'Checking...'
                : _signup.emailCheck.value == FieldCheck.taken
                    ? 'Email is taken.'
                    : _signup.emailCheck.value == FieldCheck.available
                        ? 'Email is available.'
                        : null,
            helperColor: _signup.emailCheck.value == FieldCheck.taken
                ? Colors.red
                : _signup.emailCheck.value == FieldCheck.available
                    ? Colors.green
                    : AppColors.blue,
            onChanged: _signup.onEmailChanged,
          ),
        ),
        const SizedBox(height: 14),

        // Gender
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Gender',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 8),
            Obx(
              () => Row(
                children: [
                  for (final option in const ['Male', 'Female'])
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: option == 'Male' ? 8 : 0,
                        ),
                        child: GestureDetector(
                          onTap: () => _signup.gender.value = option,
                          child: Container(
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _signup.gender.value == option
                                  ? const Color(0xFFEFF6FF)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _signup.gender.value == option
                                    ? AppColors.blue
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Text(
                              option,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _signup.gender.value == option
                                    ? AppColors.blue
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Date of birth
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Date of birth',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 8),
            Obx(
              () => InkWell(
                onTap: _pickDob,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _signup.dob.value == null
                              ? 'Select date of birth'
                              : AppDate.apiDate(_signup.dob.value!),
                          style: TextStyle(
                            fontSize: 13,
                            color: _signup.dob.value == null
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 15,
                        color: Color(0xFF64748B),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Password
        _LightField(
          label: 'Password',
          hint: 'Create a password',
          controller: _password,
          obscure: !_showPassword,
          suffix: GestureDetector(
            onTap: () => setState(() => _showPassword = !_showPassword),
            child: Icon(
              _showPassword
                  ? Icons.visibility_off
                  : Icons.visibility,
              size: 14,
              color: const Color(0xFF94A3B8),
            ),
          ),
        ),
        const SizedBox(height: 14),

        Row(
          children: [
            const Flexible(
              child: Text(
                'If you have an account, you can login instead.',
                style: TextStyle(fontSize: 11, color: Color(0xFFCA8A04)),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => Get.offAllNamed(AppRoutes.login),
              child: const Row(
                children: [
                  Icon(
                    Icons.arrow_forward,
                    size: 10,
                    color: AppColors.rose,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Login',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.rose,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Obx(
          () => SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _signup.hasBlockingIssue ? null : _next,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Next',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------- step two ---

  Widget _buildStepTwo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Your location',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  title: const Text(
                    'Enable your location',
                    style: TextStyle(fontSize: 16, color: Color(0xFF0F172A)),
                  ),
                  content: const Text(
                    'Please turn on your location before proceeding so the app '
                    'can detect your current location.\n\nIf "Get my location" '
                    'doesn\'t work, search for your village, town or city '
                    'manually.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Okay'),
                    ),
                  ],
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFC4C4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.help_outline,
                  size: 13,
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Get your current location or search for it manually.',
          style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 16),

        Obx(
          () => SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _signup.locating.value ? null : _getLocation,
              icon: _signup.locating.value
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(
                      Icons.my_location,
                      size: 15,
                    ),
              label: Text(
                _signup.locating.value ? 'Getting location...' : 'Get my location',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFEFF6FF),
                foregroundColor: const Color(0xFF1D4ED8),
                side: const BorderSide(color: Color(0xFFBFDBFE)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(child: Divider(color: Color(0xFFCBD5E1), height: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'OR',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.black.withValues(alpha: 0.4),
                ),
              ),
            ),
            const Expanded(child: Divider(color: Color(0xFFCBD5E1), height: 1)),
          ],
        ),
        const SizedBox(height: 14),

        // Manual search
        TextField(
          controller: _locationSearch,
          onChanged: _signup.onSearchQueryChanged,
          style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
          decoration: InputDecoration(
            hintText: 'Search location e.g. New Baneshwor',
            hintStyle: const TextStyle(
              fontSize: 13,
              color: Color(0xFF94A3B8),
            ),
            prefixIcon: const Icon(
              Icons.search,
              size: 14,
              color: Color(0xFF94A3B8),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.blue),
            ),
          ),
        ),
        Obx(() {
          if (_signup.searching.value) {
            return const Padding(
              padding: EdgeInsets.only(top: 8, left: 4),
              child: Text(
                'Searching...',
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            );
          }

          final results = _signup.searchResults;
          if (results.isEmpty) {
            if (_signup.searchQuery.value.trim().length >= 3) {
              return const Padding(
                padding: EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  'No matching locations found',
                  style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
              );
            }
            return const SizedBox.shrink();
          }

          return Container(
            margin: const EdgeInsets.only(top: 8),
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(color: Color(0x14000000), blurRadius: 12),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: results.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (context, index) {
                final result = results[index];
                return InkWell(
                  onTap: () {
                    _signup.selectLocation(result);
                    _locationSearch.text = result.displayName;
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Text(
                      result.displayName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }),

        const SizedBox(height: 14),
        Obx(() {
          final picked = _signup.location.value;
          if (picked == null) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _coordRow(
                  'Source',
                  picked.isGps ? 'Current location' : 'Searched',
                ),
                const SizedBox(height: 6),
                _coordRow('Latitude', picked.latitude.toStringAsFixed(6)),
                const SizedBox(height: 6),
                _coordRow('Longitude', picked.longitude.toStringAsFixed(6)),
              ],
            ),
          );
        }),
        const SizedBox(height: 18),
        Row(
          children: [
            SizedBox(
              width: 110,
              height: 50,
              child: OutlinedButton(
                onPressed: () => _signup.step.value = 1,
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFF1F5F9),
                  foregroundColor: const Color(0xFF334155),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Obx(() {
                final loading = _signup.isLoading;
                return SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: loading ? null : _createAccount,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(Colors.white),
                            ),
                          )
                        : const Text(
                            'Create account',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                  ),
                );
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _coordRow(String label, String value) => Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      );
}

/// Light input matching the signup form styling.
class _LightField extends StatelessWidget {
  const _LightField({
    required this.label,
    required this.hint,
    required this.controller,
    this.keyboardType,
    this.obscure = false,
    this.helper,
    this.helperColor,
    this.inputFormatters,
    this.onChanged,
    this.suffix,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool obscure;
  final String? helper;
  final Color? helperColor;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF334155),
              ),
            ),
            if (helper != null)
              Expanded(
                child: Text(
                  '  $helper',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: helperColor),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscure,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: Color(0xFF94A3B8),
            ),
            suffixIcon: suffix == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: suffix,
                  ),
            suffixIconConstraints: const BoxConstraints(minWidth: 30),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.blue),
            ),
          ),
        ),
      ],
    );
  }
}
