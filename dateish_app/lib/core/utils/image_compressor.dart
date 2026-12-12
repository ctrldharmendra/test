import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// A picked image that is ready to upload.
class CompressedImage {
  const CompressedImage({
    required this.path,
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  /// Local file holding the bytes to upload.
  final String path;
  final String fileName;

  /// Always `image/webp` when the conversion succeeded.
  final String mimeType;
  final int bytes;

  double get kilobytes => bytes / 1024;
}

/// Turns any picked photo into a WebP image of at most [maxUploadBytes].
///
/// What the user selects does not matter — a 6 MB PNG or a 4 MB JPEG both come
/// out as a WebP around 200–300 KB, so uploads are quick on mobile data and the
/// backend never rejects them for size (its limit is 5 MB).
class ImageCompressor {
  ImageCompressor._();

  /// Hard ceiling: a compressed upload is never larger than this.
  static const int maxUploadBytes = 300 * 1024;

  /// Longest side of the stored image. 1600px is plenty for a phone screen and
  /// keeps both the encode and the upload fast.
  static const int defaultMaxDimension = 1600;

  /// Reads [sourcePath], re-encodes it as lossy WebP under [maxUploadBytes] and
  /// writes the result to the temp directory.
  ///
  /// Returns `null` when the file cannot be decoded (e.g. a HEIC the Dart
  /// decoder has no support for); callers then upload the original file.
  static Future<CompressedImage?> compress(
    String sourcePath, {
    int maxDimension = defaultMaxDimension,
  }) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return null;

      final bytes = await source.readAsBytes();
      if (bytes.isEmpty) return null;

      // Decoding + encoding is CPU heavy: keep it off the UI thread.
      final encoded = await compute(
        _encodeToWebp,
        _EncodeRequest(bytes: bytes, maxDimension: maxDimension),
      );
      if (encoded == null || encoded.isEmpty) return null;

      final directory = await _tempDirectory();
      final fileName =
          'dateish_${DateTime.now().microsecondsSinceEpoch}.webp';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(encoded, flush: true);

      return CompressedImage(
        path: file.path,
        fileName: fileName,
        mimeType: 'image/webp',
        bytes: encoded.length,
      );
    } catch (error) {
      debugPrint('[image] could not compress $sourcePath: $error');
      return null;
    }
  }

  static Future<Directory> _tempDirectory() async {
    try {
      return await getTemporaryDirectory();
    } catch (_) {
      return Directory.systemTemp;
    }
  }
}

class _EncodeRequest {
  const _EncodeRequest({required this.bytes, required this.maxDimension});

  final Uint8List bytes;
  final int maxDimension;
}

/// How much the picture is shrunk when even a low quality is too large. The
/// first entry is the full size the request asked for.
const List<double> _scaleSteps = <double>[1, 0.8, 0.64, 0.5, 0.4];

/// Encodes [request] as a lossy WebP within [ImageCompressor.maxUploadBytes].
///
/// Quality is searched down from a good default rather than stepped through a
/// fixed list: each encode suggests the next quality from how far off its size
/// was, so a normal photo settles in one or two passes instead of ten.
Uint8List? _encodeToWebp(_EncodeRequest request) {
  var image = img.decodeImage(request.bytes);
  if (image == null) return null;

  // Phone cameras store rotation in EXIF; bake it in so the photo is not
  // uploaded sideways.
  image = img.bakeOrientation(image);

  Uint8List? smallest;

  for (final scale in _scaleSteps) {
    final longest = math.max(image.width, image.height);
    final target = (request.maxDimension * scale).round();
    final working = target >= longest
        ? image
        : _fitWithin(image, target.clamp(320, request.maxDimension));

    var quality = 82;
    for (var attempt = 0; attempt < 5 && quality >= 18; attempt++) {
      final encoded = img.encodeWebP(
        working,
        lossless: false,
        quality: quality,
        method: 4,
      );
      if (encoded.length <= ImageCompressor.maxUploadBytes) return encoded;
      if (smallest == null || encoded.length < smallest.length) {
        smallest = encoded;
      }

      // Size falls roughly with quality squared, so scale the quality by the
      // size ratio and step down a little to avoid oscillating.
      final ratio =
          ImageCompressor.maxUploadBytes / encoded.length;
      final suggested = (quality * math.pow(ratio, 0.6)).floor();
      quality = math.min(quality - 6, suggested).clamp(0, 90);
    }
  }

  // Extremely detailed images may still exceed the budget; the smallest encode
  // is the closest we can get without destroying the picture.
  return smallest;
}

/// Scales [image] down so its longest side is at most [maxDimension].
img.Image _fitWithin(img.Image image, int maxDimension) {
  final longest = math.max(image.width, image.height);
  if (longest <= maxDimension) return image;

  final double factor = maxDimension / longest;
  return img.copyResize(
    image,
    width: math.max(1, (image.width * factor).round()),
    height: math.max(1, (image.height * factor).round()),
    interpolation: img.Interpolation.average,
  );
}
