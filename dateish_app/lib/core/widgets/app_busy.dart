import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';

/// Full-screen "working on it" overlay for actions that talk to the server
/// before anything visibly changes (opening a chat, optimizing a photo, …).
///
/// Without it a tap on a slow call looks like a dead button — the user taps
/// again, or walks away. It is reference counted, so nested calls are safe:
/// the overlay disappears when the last [show] has been matched by [hide].
class AppBusy {
  AppBusy._();

  static const String defaultMessage = 'Please wait…';

  static int _count = 0;
  static OverlayEntry? _entry;
  static final ValueNotifier<String> _message =
      ValueNotifier<String>(defaultMessage);

  static bool get isVisible => _count > 0;

  static void show([String message = defaultMessage]) {
    final overlay = _overlay;
    if (overlay == null) {
      debugPrint('[busy] $message');
      return;
    }

    _count++;
    _message.value = message;
    if (_entry != null) return;

    final entry = OverlayEntry(builder: (_) => _BusyView(_message));
    overlay.insert(entry);
    _entry = entry;
  }

  static void hide() {
    if (_count == 0) return;
    _count--;
    if (_count > 0) return;
    _entry?.remove();
    _entry = null;
  }

  /// Shows the overlay for the duration of [task] and always clears it, even
  /// when the task throws.
  static Future<T> run<T>(
    Future<T> Function() task, {
    String message = defaultMessage,
  }) async {
    show(message);
    try {
      return await task();
    } finally {
      hide();
    }
  }

  static OverlayState? get _overlay {
    final context = Get.context;
    if (context == null) return null;
    try {
      return Navigator.of(context, rootNavigator: true).overlay;
    } catch (_) {
      return null;
    }
  }
}

class _BusyView extends StatelessWidget {
  const _BusyView(this.message);

  final ValueNotifier<String> message;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AbsorbPointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 120),
          builder: (context, value, child) => Opacity(
            opacity: value,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.45), child: child),
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border(0.08)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.pink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<String>(
                    valueListenable: message,
                    builder: (context, value, _) => Text(
                      value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
