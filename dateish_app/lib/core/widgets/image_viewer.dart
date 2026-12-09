import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../network/api_client.dart';
import '../theme/app_colors.dart';
import '../utils/app_toast.dart';
import 'avatar.dart';

/// Full-screen image viewer used for post images and profile pictures.
///
/// Mirrors the web's PostImageViewer / DpImageViewer: black backdrop, actor row
/// on top, like toggle + count and a save-to-device action at the bottom.
class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({
    super.key,
    required this.imageUrl,
    required this.username,
    this.avatarUrl,
    this.caption,
    this.likeCount = 0,
    this.liked = false,
    this.showLike = true,
    this.onToggleLike,
  });

  final String? imageUrl;
  final String username;
  final String? avatarUrl;
  final String? caption;
  final int likeCount;
  final bool liked;
  final bool showLike;

  /// Returns the new state when the toggle succeeds.
  final Future<({bool liked, int likeCount})?> Function()? onToggleLike;

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> {
  late bool _liked = widget.liked;
  late int _likeCount = widget.likeCount;
  bool _likeLoading = false;
  bool _saving = false;

  Future<void> _toggleLike() async {
    final handler = widget.onToggleLike;
    if (handler == null || _likeLoading) return;

    setState(() => _likeLoading = true);
    try {
      final result = await handler();
      if (result != null && mounted) {
        setState(() {
          _liked = result.liked;
          _likeCount = result.likeCount;
        });
      }
    } catch (error) {
      AppToast.error('$error');
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  Future<void> _save() async {
    final url = ApiClient.resolveMediaUrl(widget.imageUrl);
    if (url.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      final directory = await getApplicationDocumentsDirectory();
      final fileName =
          'dateish-${widget.username}-${DateTime.now().millisecondsSinceEpoch}.jpg';
      final path = '${directory.path}/$fileName';

      final response = await Dio().get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Empty image');
      }
      await File(path).writeAsBytes(bytes);
      AppToast.success('Image saved to $path');
    } catch (_) {
      AppToast.error('Could not save the image');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = ApiClient.resolveMediaUrl(widget.imageUrl);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.of(context).maybePop(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: image.isEmpty
                  ? const Text(
                      'No image',
                      style: TextStyle(color: Colors.white54),
                    )
                  : CachedNetworkImage(
                      imageUrl: image,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => const Text(
                        'Could not load image',
                        style: TextStyle(color: Colors.white54),
                      ),
                    ),
            ),
            // Top bar
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: GestureDetector(
                onTap: () {},
                child: Container(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 12,
                    left: 16,
                    right: 16,
                    bottom: 16,
                  ),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xB3000000), Colors.transparent],
                    ),
                  ),
                  child: Row(
                    children: [
                      Avatar(
                        imageUrl: widget.avatarUrl,
                        size: 36,
                        name: widget.username,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '@${widget.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _RoundAction(
                        icon: Icons.close,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Bottom actions
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: () {},
                child: Container(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    top: 40,
                    bottom: MediaQuery.of(context).padding.bottom + 20,
                  ),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xCC000000), Colors.transparent],
                    ),
                  ),
                  child: Row(
                    children: [
                      if (widget.showLike)
                        _RoundAction(
                          icon: _liked ? Icons.favorite : Icons.favorite_border,
                          color: _liked ? AppColors.accent : Colors.white,
                          size: 48,
                          loading: _likeLoading,
                          onTap: _toggleLike,
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            _likeCount == 1 ? '1 like' : '$_likeCount likes',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      _RoundAction(
                        icon: Icons.download_rounded,
                        size: 48,
                        loading: _saving,
                        onTap: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.size = 40,
    this.loading = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                ),
              )
            : Icon(icon, color: color, size: size * 0.46),
      ),
    );
  }
}
