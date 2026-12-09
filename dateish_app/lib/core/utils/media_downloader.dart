import 'dart:io';

import 'package:dio/dio.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

import '../network/api_client.dart';

/// Thrown when a photo cannot be saved to the gallery, with a message that is
/// safe to show to the user.
class MediaSaveException implements Exception {
  const MediaSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Downloads post photos and writes them into the device gallery, so a post can
/// be kept from the feed's overflow menu.
class MediaDownloader {
  MediaDownloader._();

  static const String _album = 'Dateish';

  static Future<void> saveImage(String rawUrl) async {
    final url = ApiClient.resolveMediaUrl(rawUrl);
    if (url.isEmpty) {
      throw const MediaSaveException('This post has no photo to download');
    }

    // On Android 10+ this is granted implicitly; older devices (and iOS) show
    // the system prompt the first time.
    if (!await Gal.hasPermission(toAlbum: true)) {
      final granted = await Gal.requestPermission(toAlbum: true);
      if (!granted) {
        throw const MediaSaveException(
          'Allow photo access to save posts to your gallery',
        );
      }
    }

    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}/dateish_${DateTime.now().millisecondsSinceEpoch}'
      '.${_extension(url)}',
    );

    try {
      final response = await Dio().get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const MediaSaveException('Could not download this photo');
      }

      await file.writeAsBytes(bytes, flush: true);
      await Gal.putImage(file.path, album: _album);
    } on GalException catch (error) {
      throw MediaSaveException(
        error.type == GalExceptionType.permissionDenied
            ? 'Allow photo access to save posts to your gallery'
            : 'Could not save the photo to your gallery',
      );
    } on DioException catch (_) {
      throw const MediaSaveException('Could not download this photo');
    } finally {
      // The gallery already holds its own copy.
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Temp files are cleaned by the OS anyway.
      }
    }
  }

  static String _extension(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    for (final extension in const ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic']) {
      if (path.endsWith('.$extension')) {
        return extension == 'jpeg' ? 'jpg' : extension;
      }
    }
    return 'jpg';
  }
}
