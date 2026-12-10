
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/app_toast.dart';
import '../../../routes/app_routes.dart';
import '../signup/signup_controller.dart';

/// Second half of the Google flow: the account only exists in the backend after
/// the username/gender/dob/location are submitted to /api/auth/google/complete.
class GoogleCompletePage extends StatefulWidget {
  const GoogleCompletePage({super.key});

  @override
  State<GoogleCompletePage> createState() => _GoogleCompletePageState();
}

class _GoogleCompletePageState extends State<GoogleCompletePage> {
  final SignupController _signup = Get.find<SignupController>();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _locationSearch = TextEditingController();

  Map<String, dynamic> _prefill = const {};

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      final token = args['pendingSignupToken'];
      final prefill = args['prefill'];
      if (token is String) _signup.pendingSignupToken = token;
      if (prefill is Map) {
        _prefill = Map<String, dynamic>.from(prefill);
        _signup.googlePrefill = _prefill;
      }
    }

    if (_signup.pendingSignupToken.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppToast.error('Signup session expired, please try again');
        Get.offAllNamed(AppRoutes.login);
      });
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _locationSearch.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _signup.dob.value ?? DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(1940),
      lastDate: now,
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
        title: const Text(
          'Turn on your location',
          style: TextStyle(fontSize: 16, color: Color(0xFF0F172A)),
        ),
        content: Text(
          error,
          style: const TextStyle(
            fontSize: 13,
            height: 1.45,
            color: Color(0xFF475569),
          ),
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

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_username.text.trim().isEmpty ||
        _signup.gender.value.isEmpty ||
        _signup.dob.value == null) {
      AppToast.error('Please fill all fields');
      return;
    }

    final ageError = SignupController.validateAge(_signup.dob.value);
    if (ageError != null) {
      AppToast.error(ageError);
      return;
    }

    await _signup.submitGoogle(
      username: _username.text.trim(),
      genderValue: _signup.gender.value,
      dateOfBirth: _signup.dob.value!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = '${_prefill['name'] ?? 'there'}';
    final picture = '${_prefill['picture'] ?? ''}';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAFC),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF0F172A),
        title: const Text(
          'Complete your account',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            children: [
              if (picture.isNotEmpty)
                ClipOval(
                  child: Image.network(
                    picture,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'Welcome, $name!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Just a few more details to finish setting up your account.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Username
                    Obx(
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Username',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _username,
                            onChanged: _signup.onUsernameChanged,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF0F172A),
                            ),
                            decoration: InputDecoration(
                              hintText: 'Choose a username',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF94A3B8),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                          ),
                          if (_signup.usernameCheck.value != FieldCheck.idle)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, left: 2),
                              child: Text(
                                switch (_signup.usernameCheck.value) {
                                  FieldCheck.checking => 'Checking...',
                                  FieldCheck.taken => 'Username is taken.',
                                  FieldCheck.available =>
                                    'Username is available.',
                                  FieldCheck.idle => '',
                                },
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _signup.usernameCheck.value ==
                                          FieldCheck.taken
                                      ? Colors.red
                                      : _signup.usernameCheck.value ==
                                              FieldCheck.available
                                          ? Colors.green
                                          : AppColors.blue,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Gender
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
                                padding:
                                    EdgeInsets.only(right: option == 'Male' ? 8 : 0),
                                child: GestureDetector(
                                  onTap: () => _signup.gender.value = option,
                                  child: Container(
                                    height: 46,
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
                    const SizedBox(height: 14),

                    // DOB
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
                          height: 46,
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
                    const SizedBox(height: 16),

                    // Location
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _signup.locating.value ? null : _getLocation,
                        icon: const Icon(
                          Icons.my_location,
                          size: 14,
                        ),
                        label: const Text(
                          'Get my location',
                          style: TextStyle(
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
                    const SizedBox(height: 10),
                    TextField(
                      controller: _locationSearch,
                      onChanged: _signup.onSearchQueryChanged,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Or search location',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF94A3B8),
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          size: 13,
                          color: Color(0xFF94A3B8),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                    Obx(() {
                      final results = _signup.searchResults;
                      if (results.isEmpty) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(top: 8),
                        constraints: const BoxConstraints(maxHeight: 200),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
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
                    Obx(() {
                      final picked = _signup.location.value;
                      if (picked == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          '✓ Location set '
                          '(${picked.isGps ? 'current location' : 'searched'})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Obx(() {
                final loading = _signup.isLoading;
                return SizedBox(
                  height: 50,
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: loading ? null : _submit,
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
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Get.offAllNamed(AppRoutes.login),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
