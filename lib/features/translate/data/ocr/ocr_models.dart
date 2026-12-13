import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';
import 'package:yoru/core/di/register_module.dart';
import 'package:yoru/features/translate/data/ocr/onnx_patch.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';

/// PaddleOCR v5 mobile models in ONNX (Apache-2.0), as RapidOCR publishes
/// them. Downloaded on first use into `<app support>/ocr/`.
const _modelsBase =
    'https://www.modelscope.cn/models/RapidAI/RapidOCR/resolve/v3.10.0';

/// Finds the text lines on a page, any script.
const _detection = 'onnx/PP-OCRv5/det/ch_PP-OCRv5_det_mobile.onnx';

/// Finds the balloons and blocks of lettering on a page: RT-DETR v2 trained
/// on manga, webtoons, manhua and Western comics, int8 (Apache-2.0).
/// Optional: without it lines are grouped by how they are laid out alone.
const _regionsUrl =
    'https://huggingface.co/ogkalu/comic-text-and-bubble-detector/resolve/'
    'main/detector-v4-s_int8.onnx';

/// Reads lines: the model and its character list, per [OcrScript].
const _recognition = <OcrScript, (String, String)>{
  // Chinese, Japanese (also vertical) and English in one model.
  OcrScript.cjk: (
    'onnx/PP-OCRv5/rec/ch_PP-OCRv5_rec_mobile.onnx',
    'paddle/PP-OCRv5/rec/ch_PP-OCRv5_rec_mobile/ppocrv5_dict.txt',
  ),
  OcrScript.korean: (
    'onnx/PP-OCRv5/rec/korean_PP-OCRv5_rec_mobile.onnx',
    'paddle/PP-OCRv5/rec/korean_PP-OCRv5_rec_mobile/ppocrv5_korean_dict.txt',
  ),
  OcrScript.english: (
    'onnx/PP-OCRv5/rec/en_PP-OCRv5_rec_mobile.onnx',
    'paddle/PP-OCRv5/rec/en_PP-OCRv5_rec_mobile/ppocrv5_en_dict.txt',
  ),
  OcrScript.latin: (
    'onnx/PP-OCRv5/rec/latin_PP-OCRv5_rec_mobile.onnx',
    'paddle/PP-OCRv5/rec/latin_PP-OCRv5_rec_mobile/ppocrv5_latin_dict.txt',
  ),
};

/// PP-OCRv6 small recognition fine-tuned on manga lettering (Apache-2.0):
/// Japanese, read with [OcrModel.manga]. Its classes are PP-OCRv6's
/// character list (Apache-2.0), then a space, as v5's.
const _mangaRecognition = (
  'https://huggingface.co/fumetodev/PP-OCRv6_small_rec_manga_ONNX/resolve/'
      '1ef01f78c59f6f66389c9722fd2d0ab761680ea9/ppocr-rec-v6-small-manga.onnx',
  'https://raw.githubusercontent.com/PaddlePaddle/PaddleOCR/'
      'b03f46425e8ff4442b268ce449e3eef758146cd4/ppocr/utils/dict/'
      'ppocrv6_dict.txt',
);

/// URLs of the recognition model and its character list reading [script]
/// with [model].
(String, String) _recognitionUrls(OcrScript script, OcrModel model) {
  if (model == OcrModel.manga) return _mangaRecognition;
  final (rec, dict) = _recognition[script]!;
  return ('$_modelsBase/$rec', '$_modelsBase/$dict');
}

/// Local files of the models for one script: the detector, the recognizer
/// (patched by [withBestClass]) and its character list, one per line; and
/// the balloon detector, null when it could not be downloaded.
typedef OcrModelFiles = ({
  String detection,
  String recognition,
  String dictionary,
  String? regions,
});

/// The OCR models on this device: downloads them when first needed.
@lazySingleton
class OcrModels {
  OcrModels(@Named(filesDio) this._dio);

  final Dio _dio;

  late final Future<Directory> _dir = () async {
    final dir = Directory(
      '${(await getApplicationSupportDirectory()).path}/ocr',
    );
    await dir.create(recursive: true);
    return dir;
  }();

  final _ready = <(OcrScript, OcrModel), Future<OcrModelFiles>>{};

  /// The models for [script] read with [model], downloading what is
  /// missing. Concurrent calls share one download; a failed one is tried
  /// again next time.
  Future<OcrModelFiles> ensure(
    OcrScript script, [
    OcrModel model = OcrModel.standard,
  ]) {
    final key = (script, model);
    final ready = _ready[key] ??= _ensure(script, model);
    ready.then(
      (_) {},
      onError: (Object _) {
        _ready.remove(key);
      },
    );
    return ready;
  }

  /// Whether the models for [script] read with [model] are on the device
  /// already.
  Future<bool> has(
    OcrScript script, [
    OcrModel model = OcrModel.standard,
  ]) async {
    final dir = (await _dir).path;
    final (rec, dict) = _recognitionUrls(script, model);
    for (final path in [_detection, rec, dict]) {
      if (!await File('$dir/${path.split('/').last}').exists()) return false;
    }
    return true;
  }

  Future<OcrModelFiles> _ensure(OcrScript script, OcrModel model) async {
    final (rec, dict) = _recognitionUrls(script, model);
    final files = await Future.wait([
      _file(_detection),
      _download(rec),
      _download(dict),
    ]);
    return (
      detection: files[0],
      recognition: await _withBestClass(files[1]),
      dictionary: files[2],
      regions: await _regions(),
    );
  }

  /// The balloon detector, or null when it cannot be downloaded: pages are
  /// still read, their lines grouped without it.
  Future<String?> _regions() async {
    try {
      return await _download(_regionsUrl);
    } catch (e) {
      debugPrint('OCR: no balloon detector: $e');
      return null;
    }
  }

  /// [model] patched by [withBestClass], made once beside it.
  Future<String> _withBestClass(String model) async {
    final patched = File(model.replaceFirst(RegExp(r'\.onnx$'), '.best.onnx'));
    if (await patched.exists() && await patched.length() > 0) {
      return patched.path;
    }
    final part = File('${patched.path}.part');
    await Isolate.run(() async {
      final bytes = await File(model).readAsBytes();
      await part.writeAsBytes(withBestClass(bytes), flush: true);
    });
    await part.rename(patched.path);
    return patched.path;
  }

  /// [path] on the server as a local file, downloaded once (to a temporary
  /// name first, so a cut download is never taken for a model).
  Future<String> _file(String path) => _download('$_modelsBase/$path');

  /// [url] as a local file named as its last segment, downloaded once.
  Future<String> _download(String url) async {
    final local = File('${(await _dir).path}/${url.split('/').last}');
    if (await local.exists() && await local.length() > 0) return local.path;
    final part = File('${local.path}.part');
    debugPrint('OCR: downloading $url');
    await _dio.download(
      url,
      part.path,
      options: Options(receiveTimeout: const Duration(minutes: 5)),
    );
    await part.rename(local.path);
    return local.path;
  }

  /// Bytes the downloaded models take.
  Future<int> size() async {
    var total = 0;
    await for (final f in (await _dir).list()) {
      if (f is File) total += await f.length();
    }
    return total;
  }

  /// Removes every downloaded model.
  Future<void> delete() async {
    _ready.clear();
    final dir = await _dir;
    await for (final f in dir.list()) {
      await f.delete(recursive: true);
    }
  }
}
