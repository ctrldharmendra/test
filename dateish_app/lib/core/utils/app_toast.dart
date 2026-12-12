import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';

/// Lightweight toast used across the app.
///
/// Rendered in the navigator overlay instead of `Get.snackbar` so it is fast
/// and never piles up: a button tapped five times shows one toast, not five.
/// Rules:
///  * at most two toasts are on screen, a third pushes the oldest out,
///  * an identical toast (same title + message) while one is showing only
///    restarts its timer instead of adding a duplicate,
///  * in/out animation is ~130ms and a toast lives 1.8s, so it never feels
///    sluggish or blocks the screen.
class AppToast {
  AppToast._();

  static const Duration _visibleFor = Duration(milliseconds: 1800);
  static const Duration _animation = Duration(milliseconds: 130);
  static const int _maxVisible = 2;

  static final ValueNotifier<List<_ToastData>> _toasts =
      ValueNotifier<List<_ToastData>>(const <_ToastData>[]);
  static OverlayEntry? _entry;
  static int _sequence = 0;

  static void success(String message, {String title = 'Success'}) => _show(
    title: title,
    message: message,
    icon: Icons.check_circle,
    accent: AppColors.online,
  );

  static void error(String message, {String title = 'Something went wrong'}) =>
      _show(
        title: title,
        message: message,
        icon: Icons.error_outline,
        accent: AppColors.accent,
      );

  static void info({required String title, required String message}) => _show(
    title: title,
    message: message,
    icon: Icons.notifications_none,
    accent: AppColors.pink,
  );

  static void _show({
    required String title,
    required String message,
    required IconData icon,
    required Color accent,
  }) {
    final overlay = _overlay;
    if (overlay == null) {
      // No UI attached (e.g. during tests) — still surface the message.
      debugPrint('[$title] $message');
      return;
    }

    // Same message already on screen: keep it, just give it a full lifetime.
    for (final toast in _toasts.value) {
      if (toast.title == title && toast.message == message) {
        toast.restart();
        return;
      }
    }

    final toast = _ToastData(
      id: ++_sequence,
      title: title,
      message: message,
      icon: icon,
      accent: accent,
      duration: _visibleFor,
    );

    final next = [..._toasts.value, toast];
    // Drop the oldest so rapid taps never stack a wall of toasts.
    while (next.length > _maxVisible) {
      next.removeAt(0);
    }
    _toasts.value = next;

    if (_entry == null) {
      final entry = OverlayEntry(builder: (_) => _ToastHost(_toasts));
      overlay.insert(entry);
      _entry = entry;
    }
  }

  static void _dismiss(int id) {
    final next = _toasts.value.where((toast) => toast.id != id).toList();
    _toasts.value = next;
    if (next.isEmpty) _removeHost();
  }

  static void _removeHost() {
    _entry?.remove();
    _entry = null;
    _toasts.value = const <_ToastData>[];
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

  static Duration get animationDuration => _animation;
}

class _ToastData {
  _ToastData({
    required this.id,
    required this.title,
    required this.message,
    required this.icon,
    required this.accent,
    required this.duration,
  });

  final int id;
  final String title;
  final String message;
  final IconData icon;
  final Color accent;
  final Duration duration;

  /// Bumped when the same message is triggered again so the card resets its
  /// timer (and re-animates if it was already on its way out).
  final ValueNotifier<int> restarts = ValueNotifier<int>(0);

  void restart() => restarts.value++;
}

class _ToastHost extends StatelessWidget {
  const _ToastHost(this.toasts);

  final ValueNotifier<List<_ToastData>> toasts;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<List<_ToastData>>(
          valueListenable: toasts,
          builder: (context, items, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in items)
                    _ToastCard(key: ValueKey<int>(item.id), data: item),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({super.key, required this.data});

  final _ToastData data;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppToast.animationDuration,
  );
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _scheduleDismiss();
    widget.data.restarts.addListener(_onRestarted);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.data.restarts.removeListener(_onRestarted);
    _controller.dispose();
    super.dispose();
  }

  void _scheduleDismiss() {
    _timer?.cancel();
    _timer = Timer(widget.data.duration, _dismiss);
  }

  void _onRestarted() {
    if (!mounted || _dismissing) return;
    _scheduleDismiss();
    if (_controller.status != AnimationStatus.completed) _controller.forward();
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    await _controller.reverse();
    AppToast._dismiss(widget.data.id);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -0.35),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(
          opacity: curved,
          child: GestureDetector(
            onTap: _dismiss,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  data.accent.withValues(alpha: 0.16),
                  AppColors.toastBackground,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: data.accent.withValues(alpha: 0.5),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(data.icon, color: data.accent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          data.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          data.message,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xB3FFFFFF),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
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
