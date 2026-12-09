import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Delivery state of an outgoing message: sending → sent → delivered → read.
class MessageStatusIcon extends StatelessWidget {
  const MessageStatusIcon({super.key, required this.status, this.size = 12});

  final String status;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'sending':
        return Icon(
          Icons.schedule,
          size: size,
          color: Colors.white.withValues(alpha: 0.3),
        );
      case 'failed':
        return Icon(Icons.error_outline, size: size, color: AppColors.accent);
      case 'read':
        return Icon(
          Icons.done_all,
          size: size,
          color: AppColors.readTick,
          shadows: const [
            Shadow(color: Color(0x5538BDF8), blurRadius: 5),
          ],
        );
      case 'delivered':
        return Icon(
          Icons.done_all,
          size: size,
          color: Colors.white.withValues(alpha: 0.6),
        );
      case 'sent':
      default:
        return Icon(
          Icons.done,
          size: size,
          color: Colors.white.withValues(alpha: 0.4),
        );
    }
  }
}
