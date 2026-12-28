import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_handle.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_record.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/corrected_dart.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/retention_policy.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// File-backed [CaptureStore] for mobile/desktop (#381). Conditionally imported
/// in place of the web stub; only ever loaded where `dart:io` exists.
///
/// Each capture is two files in [baseDir]: `<gameId>_<handle>.jpg` (the 800×800
/// frame) and `<gameId>_<handle>.json` (the sidecar). [baseDir] is injectable
/// so tests run against a temp directory; production resolves it via
/// [openDefaultCaptureStore].
class FileCaptureStore implements CaptureStore {
  final Directory baseDir;

  FileCaptureStore(this.baseDir);

  @override
  bool get isSupported => true;

  String _stem(String gameId, CaptureHandle handle) => '${gameId}_${handle.key}';

  File _frameFile(String stem) => File(p.join(baseDir.path, '$stem.jpg'));
  File _sidecarFile(String stem) => File(p.join(baseDir.path, '$stem.json'));

  @override
  Future<void> save(CaptureRecord record, Uint8List frameBytes) async {
    await baseDir.create(recursive: true);
    final stem = _stem(record.gameId, record.handle);
    await _frameFile(stem).writeAsBytes(frameBytes, flush: true);
    await _sidecarFile(stem)
        .writeAsString(jsonEncode(record.toJson()), flush: true);
  }

  @override
  Future<void> applyCorrection(String gameId, CaptureHandle handle,
      List<CorrectedDart> corrected) async {
    final file = _sidecarFile(_stem(gameId, handle));
    if (!await file.exists()) return;
    final record = CaptureRecord.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>);
    await file.writeAsString(
        jsonEncode(record.withCorrection(corrected).toJson()),
        flush: true);
  }

  @override
  Future<List<CaptureRecord>> list() async {
    if (!await baseDir.exists()) return const [];
    final records = <CaptureRecord>[];
    await for (final entity in baseDir.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        records.add(CaptureRecord.fromJson(
            jsonDecode(await entity.readAsString()) as Map<String, dynamic>));
      }
    }
    return records;
  }

  @override
  Future<void> enforceRetention(RetentionPolicy policy) async {
    if (!await baseDir.exists()) return;
    final metas = <CaptureMeta>[];
    for (final record in await list()) {
      final stem = _stem(record.gameId, record.handle);
      final frame = _frameFile(stem);
      final sidecar = _sidecarFile(stem);
      final size = (await frame.exists() ? await frame.length() : 0) +
          (await sidecar.exists() ? await sidecar.length() : 0);
      metas.add(CaptureMeta(
        gameId: record.gameId,
        handle: record.handle,
        sizeBytes: size,
        timestamp: record.timestamp,
        wasCorrected: record.wasCorrected,
        hasOcclusion: record.occludedDarts.isNotEmpty,
      ));
    }
    for (final meta in policy.selectForPruning(metas)) {
      final stem = _stem(meta.gameId, meta.handle);
      await _deleteIfExists(_frameFile(stem));
      await _deleteIfExists(_sidecarFile(stem));
    }
  }

  @override
  Future<void> writeExportZip(String destPath,
      {void Function(double)? onProgress,
      List<({String archivePath, String content})> extraFiles =
          const []}) async {
    // Stream each capture file straight to the zip on disk (#468). The archive
    // package's ZipFileEncoder reads via InputFileStream and writes via
    // OutputFileStream, so peak memory is bounded by chunk buffers — never the
    // whole (up-to-250 MB) capture folder, which the old in-memory
    // Archive/ZipEncoder.encode path crashed on.
    final files = <File>[];
    if (await baseDir.exists()) {
      await for (final entity in baseDir.list()) {
        if (entity is File &&
            (entity.path.endsWith('.json') || entity.path.endsWith('.jpg'))) {
          files.add(entity);
        }
      }
    }
    final total = files.length + extraFiles.length;
    final encoder = ZipFileEncoder()..create(destPath);
    try {
      var done = 0;
      for (final file in files) {
        // STORE (no deflate): frames are already-compressed JPEG so re-encoding
        // wastes CPU for ~no size gain; sidecars are tiny. Flat basenames keep
        // the probe's `dartlodge-export-*.zip` ingest contract.
        await encoder.addFile(file, p.basename(file.path), ZipFileEncoder.STORE);
        onProgress?.call(++done / total);
      }
      // In-memory extras (#686): recorded session bundles under `sessions/`.
      // Tiny JSON, so DEFLATE is fine. They live in a subfolder, leaving the
      // root flat-name capture contract untouched.
      for (final extra in extraFiles) {
        final bytes = utf8.encode(extra.content);
        encoder.addArchiveFile(
            ArchiveFile(extra.archivePath, bytes.length, bytes));
        onProgress?.call(++done / total);
      }
    } finally {
      await encoder.close();
    }
    if (total == 0) onProgress?.call(1);
  }

  @override
  Future<void> clear() async {
    if (!await baseDir.exists()) return;
    await for (final entity in baseDir.list()) {
      if (entity is File &&
          (entity.path.endsWith('.json') || entity.path.endsWith('.jpg'))) {
        await entity.delete();
      }
    }
  }

  Future<void> _deleteIfExists(File f) async {
    if (await f.exists()) await f.delete();
  }
}

/// Resolve the default on-device capture store (under application support).
Future<CaptureStore> openDefaultCaptureStore() async {
  final support = await getApplicationSupportDirectory();
  return FileCaptureStore(Directory(p.join(support.path, 'auto_scorer', 'captures')));
}

/// Reserve a temp-dir path for an export zip (#381 §6). The file is named
/// `dartlodge-export-<ts>.zip` (matching the probe's ingest glob
/// `dartlodge-export-*.zip`); the name is constructed here so call sites can't
/// deviate from the contract. `<ts>` is a filename-safe UTC stamp
/// (`yyyyMMdd-HHmmssZ`) so collected exports read as a date/time and sort
/// chronologically — no colons/spaces (safe on all filesystems and the glob).
/// The caller streams the zip to this path (`CaptureStore.writeExportZip`) then
/// shares it via [shareCaptureZipFile].
Future<String> reserveExportZipPath() async {
  final tmp = await getTemporaryDirectory();
  return p.join(tmp.path, 'dartlodge-export-${_exportStamp()}.zip');
}

/// Delete every `dartlodge-export-*.zip` left in the temp dir. An export the
/// player did not send ("Not now", or Back on the pre-send screen) leaves a
/// full copy of the recordings there, so deleting the recordings must delete
/// these too. Best-effort per file: one locked file does not stop the rest.
Future<void> deleteExportZips() async {
  final tmp = await getTemporaryDirectory();
  if (!await tmp.exists()) return;
  await for (final entity in tmp.list()) {
    final name = p.basename(entity.path);
    if (entity is File &&
        name.startsWith('dartlodge-export-') &&
        name.endsWith('.zip')) {
      try {
        await entity.delete();
      } catch (_) {
        // Best-effort: keep going with the other zips.
      }
    }
  }
}

/// Size in bytes of an already-written export zip, or 0 when it is missing.
/// Used by the pre-send screen (#744) to state how big the file is before the
/// player sends it.
Future<int> exportZipSizeBytes(String path) async {
  final file = File(path);
  return await file.exists() ? file.length() : 0;
}

/// Hand an already-written export zip at [path] to the OS share sheet — no
/// photo-library permission needed, and no in-memory copy of the (possibly
/// large) zip (#468).
Future<void> shareCaptureZipFile(String path) async {
  await SharePlus.instance.share(ShareParams(
    files: [XFile(path, mimeType: 'application/zip')],
    subject: 'DartLodge training data',
  ));
}

/// Filename-safe UTC timestamp (`yyyyMMdd-HHmmssZ`) for the export zip name.
String _exportStamp() {
  final now = DateTime.now().toUtc();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${now.year.toString().padLeft(4, '0')}${two(now.month)}${two(now.day)}'
      '-${two(now.hour)}${two(now.minute)}${two(now.second)}Z';
}
