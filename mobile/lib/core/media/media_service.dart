/// Native Hardware-Accelerated Image Pipeline: Gallery, Camera, Smart Cropper,
/// Clipboard Paste, URL Download (25MB cap), Dimension Decoding & API Optimization.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../prompt_engine/aspect_ratio_utils.dart';
import 'native_bridge.dart';

@immutable
class LoadedImage {
  const LoadedImage({
    required this.bytes,
    required this.mime,
    required this.width,
    required this.height,
    this.sourceLabel = '',
    this.filePath,
  });

  final Uint8List bytes;
  final String mime;
  final int width;
  final int height;
  final String sourceLabel;
  final String? filePath;

  String get aspectRatio => computeAspectRatio(width, height);
  String get dimensionsBadge =>
      width > 0 && height > 0 ? '$width × $height  ·  $aspectRatio' : '';
}

class OptimizedApiImage {
  const OptimizedApiImage({
    required this.bytes,
    required this.mime,
    required this.origWidth,
    required this.origHeight,
  });

  final Uint8List bytes;
  final String mime;
  final int origWidth;
  final int origHeight;
}

class MediaService {
  MediaService({Dio? dio})
      : _picker = ImagePicker(),
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 25),
                headers: const <String, Object>{
                  'User-Agent': 'Mozilla/5.0 (Linux; Android 15) PromptCraft/2.0',
                },
              ),
            );

  final ImagePicker _picker;
  final Dio _dio;

  String _mimeFromPath(String path) {
    final ext = p.extension(path).toLowerCase();
    return switch (ext) {
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      '.bmp' => 'image/bmp',
      '.heic' => 'image/heic',
      '.heif' => 'image/heif',
      '.avif' => 'image/avif',
      _ => 'image/jpeg',
    };
  }

  /// Fast native Skia/Impeller header/frame decoding to get true width x height.
  Future<({int width, int height})> decodeDimensions(Uint8List bytes) async {
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      frame = await codec.getNextFrame();
      final w = frame.image.width;
      final h = frame.image.height;
      return (width: w, height: h);
    } catch (_) {
      return (width: 0, height: 0);
    } finally {
      frame?.image.dispose();
      codec?.dispose();
    }
  }

  Future<LoadedImage> fromBytes(
    Uint8List bytes, {
    String mime = 'image/jpeg',
    String sourceLabel = '',
    String? filePath,
  }) async {
    final dims = await decodeDimensions(bytes);
    return LoadedImage(
      bytes: bytes,
      mime: mime,
      width: dims.width,
      height: dims.height,
      sourceLabel: sourceLabel,
      filePath: filePath,
    );
  }

  Future<LoadedImage?> fromFilePath(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return fromBytes(
      bytes,
      mime: _mimeFromPath(path),
      sourceLabel: p.basename(path),
      filePath: path,
    );
  }

  Future<LoadedImage?> pickFromGallery() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return fromBytes(
      bytes,
      mime: _mimeFromPath(picked.path),
      sourceLabel: picked.name,
      filePath: picked.path,
    );
  }

  Future<LoadedImage?> captureFromCamera() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return fromBytes(
      bytes,
      mime: 'image/jpeg',
      sourceLabel: picked.name,
      filePath: picked.path,
    );
  }

  /// Smart Region Cropper (Android native uCrop) — mobile upgrade to Windows Region Snipper!
  Future<LoadedImage?> cropImage(
    LoadedImage image, {
    required String toolbarTitle,
    required Color toolbarColor,
    required Color accentColor,
  }) async {
    String sourcePath;
    if (image.filePath != null && await File(image.filePath!).exists()) {
      sourcePath = image.filePath!;
    } else {
      final tmp = await getTemporaryDirectory();
      final f = File(
        p.join(tmp.path, 'crop_src_${DateTime.now().millisecondsSinceEpoch}.jpg'),
      );
      await f.writeAsBytes(image.bytes, flush: true);
      sourcePath = f.path;
    }

    final cropped = await ImageCropper().cropImage(
      sourcePath: sourcePath,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 94,
      uiSettings: <PlatformUiSettings>[
        AndroidUiSettings(
          toolbarTitle: toolbarTitle,
          toolbarColor: toolbarColor,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: accentColor,
          initAspectRatio: CropAspectRatioPreset.original,
          lockAspectRatio: false,
          aspectRatioPresets: const <CropAspectRatioPresetData>[
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.square,
            CropAspectRatioPreset.ratio4x3,
            CropAspectRatioPreset.ratio3x2,
            CropAspectRatioPreset.ratio16x9,
          ],
        ),
      ],
    );

    if (cropped == null) return null;
    final bytes = await cropped.readAsBytes();
    return fromBytes(
      bytes,
      mime: 'image/jpeg',
      sourceLabel: 'Cropped',
      filePath: cropped.path,
    );
  }

  /// Downloads an image from an HTTP(S) URL with a strict 25 MB safety limit.
  Future<LoadedImage> downloadFromUrl(
    String rawUrl, {
    CancelToken? cancelToken,
  }) async {
    final url = rawUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      throw Exception('URL must start with http:// or https://');
    }

    final resp = await _dio.get<List<int>>(
      url,
      cancelToken: cancelToken,
      options: Options(responseType: ResponseType.bytes),
    );

    final raw = resp.data;
    if (raw == null || raw.isEmpty) {
      throw Exception('Empty image response.');
    }
    if (raw.length > maxUrlDownloadBytes) {
      throw Exception('Image exceeds 25 MB limit.');
    }

    final bytes = Uint8List.fromList(raw);
    final contentType =
        (resp.headers.value('content-type') ?? 'image/jpeg').split(';').first.trim();
    final safeMime = contentType.startsWith('image/') ? contentType : 'image/jpeg';

    final loaded = await fromBytes(bytes, mime: safeMime, sourceLabel: url);
    if (loaded.width == 0 || loaded.height == 0) {
      throw Exception('The URL did not return a valid supported image.');
    }
    return loaded;
  }

  /// Smart Android Paste: reads image from native Android clipboard OR downloads URL text.
  Future<LoadedImage?> pasteFromClipboard() async {
    final nativeImg = await NativeAndroidBridge.getClipboardImage();
    if (nativeImg != null) {
      return fromBytes(
        nativeImg.bytes,
        mime: nativeImg.mime,
        sourceLabel: 'Clipboard',
      );
    }

    final clipText = await Clipboard.getData(Clipboard.kTextPlain);
    final txt = clipText?.text?.trim() ?? '';
    if (txt.startsWith('http://') || txt.startsWith('https://')) {
      return downloadFromUrl(txt);
    }
    return null;
  }

  /// Hardware-accelerated Android image optimization matching desktop's optimize_image_for_api.
  Future<OptimizedApiImage> optimizeForApi(
    LoadedImage image, {
    int maxDim = 2048,
  }) async {
    final origW = image.width;
    final origH = image.height;
    final largest = origW > origH ? origW : origH;
    final safeMime = image.mime.toLowerCase();
    final standardMime =
        safeMime == 'image/jpeg' || safeMime == 'image/png' || safeMime == 'image/webp';

    final needsConvert = !standardMime ||
        largest > maxDim ||
        image.bytes.length > 1800000;

    if (!needsConvert) {
      return OptimizedApiImage(
        bytes: image.bytes,
        mime: safeMime,
        origWidth: origW,
        origHeight: origH,
      );
    }

    try {
      final compressed = await FlutterImageCompress.compressWithList(
        image.bytes,
        minWidth: maxDim,
        minHeight: maxDim,
        quality: 90,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: true,
        keepExif: false,
      );
      if (compressed.isNotEmpty) {
        return OptimizedApiImage(
          bytes: compressed,
          mime: 'image/jpeg',
          origWidth: origW,
          origHeight: origH,
        );
      }
    } catch (_) {
      // Fallback to original bytes on unsupported simulator platforms
    }

    return OptimizedApiImage(
      bytes: image.bytes,
      mime: standardMime ? safeMime : 'image/jpeg',
      origWidth: origW,
      origHeight: origH,
    );
  }

  /// Generates a crisp 640px JPEG thumbnail for SQLite history cards.
  Future<Uint8List?> createHistoryThumbnail(Uint8List sourceBytes) async {
    try {
      final thumb = await FlutterImageCompress.compressWithList(
        sourceBytes,
        minWidth: 640,
        minHeight: 640,
        quality: 86,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: true,
      );
      return thumb.isNotEmpty ? thumb : sourceBytes;
    } catch (_) {
      return sourceBytes;
    }
  }
}
