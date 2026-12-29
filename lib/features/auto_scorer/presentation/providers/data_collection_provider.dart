import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

// Web-guarded: the file-backed store (dart:io / share_plus) is swapped for a
// no-op stub on web so `flutter run -d chrome` still builds (#377 §8).
import 'package:dart_lodge/features/auto_scorer/data/capture/capture_stub.dart'
    if (dart.library.io) 'package:dart_lodge/features/auto_scorer/data/capture/capture_io.dart';

part 'data_collection_provider.g.dart';

const _kCollectTrainingDataKey = 'auto_scorer_collect_training_data';
const _kCaptureModeKey = 'auto_scorer_capture_mode';

/// Which frames the capture pipeline persists when data collection is on (#457):
/// [all] captures every dart emission; [partial] (the default since #686) saves
/// only the frames worth training on, so the dataset isn't flooded with
/// easy/correct examples: the model's mistakes (a correction or a manual entry)
/// and the darts most likely hidden by a newer one.
enum CaptureMode { all, partial }

/// The training-photo capture opt-in (#381 §6) — distinct from the "Use
/// auto-scoring" switch (#382). Default **off**: we never silently hoard board
/// photos. Since #686 the single "Record for debugging & training" Settings
/// toggle drives this together with [SessionRecordingEnabled]; this is the
/// persisted state + gating the capture pipeline consults.
@Riverpod(keepAlive: true)
class DataCollectionEnabled extends _$DataCollectionEnabled {
  @override
  Future<bool> build() async {
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    return prefs.getBool(_kCollectTrainingDataKey) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setBool(_kCollectTrainingDataKey, enabled);
    state = AsyncData(enabled);
  }
}

/// Persisted [CaptureMode] (#457), default [CaptureMode.partial] (#686): for a
/// 1.0 user the useful contribution is the model's mistakes (corrected frames),
/// not a flood of easy/correct examples — so "Mistakes only" is the sane
/// default. Only meaningful while data collection is on.
@Riverpod(keepAlive: true)
class CaptureModeSetting extends _$CaptureModeSetting {
  @override
  Future<CaptureMode> build() async {
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    final stored = prefs.getString(_kCaptureModeKey);
    return CaptureMode.values.firstWhere(
      (m) => m.name == stored,
      orElse: () => CaptureMode.partial,
    );
  }

  Future<void> setMode(CaptureMode mode) async {
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setString(_kCaptureModeKey, mode.name);
    state = AsyncData(mode);
  }
}

/// The on-device capture store (file-backed on mobile, no-op on web). Consumers
/// gate on [CaptureStore.isSupported] before offering capture/export.
@Riverpod(keepAlive: true)
Future<CaptureStore> captureStore(Ref ref) => openDefaultCaptureStore();
