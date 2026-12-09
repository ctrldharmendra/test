import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../network/session_store.dart';
import '../theme/app_colors.dart';
import '../utils/app_toast.dart';

/// Lets the user point the app at the backend.
///
/// The web app talks to its own origin; a phone needs an explicit host, so the
/// address is editable and persisted (default: Android emulator 10.0.2.2:3000).
class ServerAddressButton extends StatelessWidget {
  const ServerAddressButton({super.key, this.light = false});

  final bool light;

  Future<void> _open(BuildContext context) async {
    final controller = TextEditingController(text: AppConfig.baseUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Server address',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the address where the Next.js backend is running.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                hintText: 'http://192.168.1.5:3000',
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.06),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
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
            onPressed: () =>
                Navigator.of(context).pop(controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;
    if (!result.startsWith('http://') && !result.startsWith('https://')) {
      AppToast.error('Address must start with http:// or https://');
      return;
    }
    await SessionStore.setBaseUrl(result);
    AppToast.success('Server set to ${AppConfig.baseUrl}');
  }

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.black54 : Colors.white.withValues(alpha: 0.35);
    return TextButton.icon(
      onPressed: () => _open(context),
      icon: Icon(Icons.dns_outlined, size: 13, color: color),
      label: Text(
        AppConfig.baseUrl.replaceFirst('http://', ''),
        style: TextStyle(fontSize: 10, color: color),
      ),
    );
  }
}
