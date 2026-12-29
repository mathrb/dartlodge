import 'dart:typed_data';

import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_handle.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_record.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/corrected_dart.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/occluded_dart.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/predicted_dart.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/retention_policy.dart';
import 'package:dart_lodge/features/auto_scorer/domain/detection/raw_detection.dart';
import 'package:dart_lodge/features/auto_scorer/domain/diagnostics/pipeline_timings.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_recorder.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/scoring/dart_position.dart';
import 'package:dart_lodge/features/auto_scorer/domain/scoring/emitted_dart.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/auto_advance.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/dart_tracker.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/tracked_dart.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/detection_frame.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/tracker_status.dart';

/// Result of feeding one camera frame through the session.
class SessionFrameResult {
  /// Darts newly confirmed+emitted this frame, to submit to the active game.
  /// Each carries its classified segment plus the normalised canonical impact
  /// position `(x, y)` (null when the position is detection noise, #572).
  final List<EmittedDart> emittedDarts;
  final TrackerStatus status;

  /// Stage timings for this frame (track measured here; capture is left to the
  /// camera caller). Currently unread — the diagnostics HUD
  /// that surfaced them was removed; kept on the result for now to avoid
  /// churning the session's public shape.
  final PipelineTimings timings;

  /// Best confidence per cal class `[cal1..cal4]` this frame (null = absent),
  /// for the calibration overlay's per-cal confidence readout.
  final List<double?> calConfidences;

  /// The dart-in-turn ordinal (1-based) of the FIRST dart emitted this frame, or
  /// null when none emitted. Captured synchronously at emission time so the
  /// async capture path ([persistEmittedDarts]) labels handles correctly even if
  /// another frame advances the tracker before its `capturePhoto()` resolves.
  final int? firstEmittedDartOrdinal;

  /// This frame is a board-clear after darts the camera emitted this turn — the
  /// trigger for the opt-in auto-advance (see [AutoAdvanceGate], #805). The
  /// caller still checks the opt-in before advancing.
  final bool boardClearedAfterThrow;

  /// Earlier darts of the visit a newer one most likely hides on this frame
  /// ([TrackerUpdate.occludedDarts]): worth a training capture, nothing else.
  final List<OccludedDart> occludedDarts;

  const SessionFrameResult({
    required this.emittedDarts,
    required this.status,
    this.timings = const PipelineTimings(),
    this.calConfidences = const [null, null, null, null],
    this.firstEmittedDartOrdinal,
    this.boardClearedAfterThrow = false,
    this.occludedDarts = const [],
  });
}

/// Orchestrates the assist-mode pipeline (#382): a [DetectionFrame] computed by
/// YOLOView's native streaming inference → [DartTracker] → emitted darts, plus
/// per-dart training capture. Pure glue over the pure tracker, so it is
/// unit-testable with synthetic frames; the camera plumbing (YOLOView,
/// `capturePhoto()`) lives in the widget layer.
///
/// The session never advances the turn and never talks to the game directly —
/// it returns the darts to emit (and whether a board-clear should auto-advance,
/// [SessionFrameResult.boardClearedAfterThrow]); the caller acts on them via
/// the core `DartInputSink`. Turn ownership / ordinals are supplied by the
/// caller.
class AutoScorerSession {
  AutoScorerSession({
    DartTracker? tracker,
    CaptureStore? captureStore,
    String modelVersion = 'unknown',
    SessionTraceStore? traceStore,
    String? recordingSessionId,
    String recordingGameId = '',
    DateTime? recordingStartedAt,
  })  : _tracker = tracker ?? DartTracker(),
        _captureStore = captureStore,
        _modelVersion = modelVersion {
    // Session-trace recording (#490) is opt-in: only wired when the caller
    // supplies a store + session id. The recorder captures the tracker's config
    // (the same instance this session drives) so a replay reconstructs it.
    if (traceStore != null && recordingSessionId != null) {
      _recordingStore = traceStore;
      _recordingSessionId = recordingSessionId;
      _recorder = SessionRecorder(
        header: SessionTraceHeader(
          modelVersion: modelVersion,
          gameId: recordingGameId,
          startedAt: recordingStartedAt ?? DateTime.now(),
        ),
        config: _tracker.config,
      );
    }
  }

  final DartTracker _tracker;
  final AutoAdvanceGate _autoAdvance = AutoAdvanceGate();
  final CaptureStore? _captureStore;
  final String _modelVersion;

  /// Session-trace recording (#490), null unless opt-in is on. Accumulates the
  /// per-frame detection stream in memory; flushed to [_recordingStore] on
  /// [dispose].
  SessionRecorder? _recorder;
  SessionTraceStore? _recordingStore;
  String? _recordingSessionId;

  /// Keep the most recent N recorded sessions on the device (#490).
  static const int _sessionRetention = 20;

  /// Physical darts currently tracked on the board.
  int get dartsOnBoard => _tracker.confirmedDarts.length;

  /// Default storage cap for captured frames (#381 §6): keep the data set
  /// bounded; corrected/emitted frames are pruned last (see [RetentionPolicy]).
  static const int _retentionBytes = 250 * 1024 * 1024; // 250 MB

  /// Prune old captures to stay within the storage cap. YOLOView loads its own
  /// model natively, so there is nothing else to start here.
  Future<void> start() async {
    await _captureStore
        ?.enforceRetention(const RetentionPolicy(maxBytes: _retentionBytes));
  }

  int _manualSequence = 0;
  int _correctionSequence = 0;
  int _occlusionSequence = 0;

  int _capturesPersisted = 0;

  /// Training frames actually written to the capture store during this camera
  /// session (#742). Counted here, where every `save` goes through, rather than
  /// listing the store per capture.
  ///
  /// A correction in "all" capture mode is NOT counted: it rewrites the sidecar
  /// of a frame already counted at emission. In "mistakes only" mode (the
  /// default) nothing is stored at emission, so the correction writes — and
  /// counts — a new frame.
  int get capturesPersisted => _capturesPersisted;

  /// Called after each successful persist with the new [capturesPersisted]
  /// total, so the UI can show it (and acknowledge it) without polling. Plain
  /// callback, not a Flutter listenable — this controller stays widget-free.
  void Function(int total)? onCapturePersisted;

  void _countPersisted() {
    _capturesPersisted += 1;
    onCapturePersisted?.call(_capturesPersisted);
  }

  /// The turn advanced (manual NEXT or auto-advance): reset the per-turn cap
  /// counter and the auto-advance arming. Recorded so a replay resets the cap
  /// at the same point (#491).
  void onTurnAdvanced() {
    _tracker.onTurnAdvanced();
    _autoAdvance.reset();
    _recorder?.recordSignal(TrackerSignalKind.turnAdvanced);
  }

  /// Manual "remove darts": re-baseline the tracker; returns the resulting
  /// status (phase `rebaselined`) so the caller can refresh the chip. Disarms
  /// auto-advance like any other clear (#805). Recorded so a replay
  /// re-baselines at the same point (#491).
  TrackerStatus removeDarts() {
    final status = _tracker.removeDarts().status;
    _autoAdvance.reset();
    _recorder?.recordSignal(TrackerSignalKind.removeDarts);
    return status;
  }

  /// Feed an already-computed [DetectionFrame] (YOLOView native streaming
  /// inference) through the tracker. Returns the darts to
  /// emit + status + cal confidences. Capture is separate ([persistEmittedDarts])
  /// so `capturePhoto()` is only grabbed on emission, off the hot path.
  SessionFrameResult processDetectionFrame(
    DetectionFrame frame, {
    List<RawDetection> rawDetections = const [],
    double calConfidence = 0.25,
    double dartConfidence = 0.25,
  }) {
    final trackWatch = Stopwatch()..start();
    final update = _tracker.processFrame(frame);
    final cleared = _autoAdvance.onFrame(update);
    trackWatch.stop();
    // Record the raw (pre-filter) detections + thresholds + outcome for replay
    // (#490). recordFrame is an O(1) in-memory append — no I/O on the hot path;
    // a null recorder (recording off) makes this a no-op.
    _recorder?.recordFrame(
      detections: rawDetections,
      calMinConfidence: calConfidence,
      dartMinConfidence: dartConfidence,
      update: update,
    );
    final emitted = update.newDarts.length;
    return SessionFrameResult(
      emittedDarts: _emittedFrom(update.newDarts),
      status: update.status,
      timings: PipelineTimings(track: trackWatch.elapsed),
      calConfidences: frame.calConfidences,
      // Snapshot the ordinal NOW (synchronously), before any async capture.
      firstEmittedDartOrdinal:
          emitted == 0 ? null : _tracker.dartsThisTurn - emitted + 1,
      boardClearedAfterThrow: cleared,
      occludedDarts: update.occludedDarts,
    );
  }

  /// Store training frames for the [count] darts emitted on the just-processed
  /// [frame] (YOLOView path): [bytes] is the clean full-resolution still from
  /// `YOLOViewController.capturePhoto(withOverlays: false)` — no baked-in
  /// overlay, no preview-crop. Tagged `FrameSpace.raw` with dims 0 — coord-space
  /// alignment for YOLOView captures is an open question (lab precedent). No-op
  /// without a capture store or when [count] <= 0. [occludedDarts] are the darts
  /// hidden on this same frame: its captures carry them, no second photo needed.
  Future<void> persistEmittedDarts(
    DetectionFrame frame,
    Uint8List bytes, {
    required int turnOrdinal,
    required int firstDartOrdinal,
    required String gameId,
    required int count,
    List<OccludedDart> occludedDarts = const [],
  }) async {
    final store = _captureStore;
    if (store == null || count <= 0) return;
    // [firstDartOrdinal] is snapshotted at emission time (SessionFrameResult)
    // rather than re-read from the tracker here, which could have advanced
    // during the caller's async capturePhoto() await.
    final capture =
        _Capture(bytes: bytes, space: FrameSpace.raw, width: 0, height: 0);
    for (var i = 0; i < count; i++) {
      await store.save(
        _recordFor(
          frame,
          gameId,
          CaptureHandle(
              turnOrdinal: turnOrdinal, dartInTurnOrdinal: firstDartOrdinal + i),
          capture,
          trigger: CaptureTrigger.auto,
          occludedDarts: occludedDarts,
        ),
        bytes,
      );
      _countPersisted();
    }
  }

  /// Store a training frame where a newer dart hides [occludedDarts]. [frame] is
  /// the one they were reported on, not the latest: the still is taken a moment
  /// later. Keyed by a per-session sequence (`t<turn>-o<seq>`), like the
  /// corrected captures. No-op without a capture store or an occluded dart.
  Future<void> persistOcclusionCapture(
    DetectionFrame frame,
    Uint8List bytes, {
    required int turnOrdinal,
    required String gameId,
    required List<OccludedDart> occludedDarts,
  }) async {
    final store = _captureStore;
    if (store == null || occludedDarts.isEmpty) return;
    _occlusionSequence += 1;
    await store.save(
      _recordFor(
        frame,
        gameId,
        CaptureHandle.occluded(
            turnOrdinal: turnOrdinal, sequence: _occlusionSequence),
        _Capture(bytes: bytes, space: FrameSpace.raw, width: 0, height: 0),
        trigger: CaptureTrigger.auto,
        occludedDarts: occludedDarts,
      ),
      bytes,
    );
    _countPersisted();
  }

  /// Manual training capture for the YOLOView path (the "capture photo" button):
  /// stores [bytes] + the current [frame]'s detections under a manual handle.
  /// `FrameSpace.raw`, dims 0 (as [persistEmittedDarts]). Returns false without a
  /// capture store.
  Future<bool> persistManualCapture(
    DetectionFrame frame,
    Uint8List bytes, {
    required int turnOrdinal,
    required String gameId,
  }) async {
    final store = _captureStore;
    if (store == null) return false;
    _manualSequence += 1;
    await store.save(
      _recordFor(
        frame,
        gameId,
        CaptureHandle.manual(turnOrdinal: turnOrdinal, sequence: _manualSequence),
        _Capture(bytes: bytes, space: FrameSpace.raw, width: 0, height: 0),
        trigger: CaptureTrigger.manual,
      ),
      bytes,
    );
    _countPersisted();
    return true;
  }

  /// Propagate a user dart-correction (#456) into the matching capture: flip
  /// its sidecar's `was_corrected` and record the corrected [segment]. Keyed by
  /// the dart handle `t<turnOrdinal>-d<dartInTurnOrdinal>` — corrections only
  /// target the current turn, so [turnOrdinal] is the overlay's live counter.
  /// No-op without a capture store, and `applyCorrection` itself no-ops if no
  /// sidecar matches the handle. The corrected dart carries no position (the
  /// game knows only the segment); the model's detected positions remain in the
  /// sidecar's `predicted_darts`.
  Future<void> applyDartCorrection({
    required String gameId,
    required int turnOrdinal,
    required int dartInTurnOrdinal,
    required String segment,
  }) async {
    final store = _captureStore;
    if (store == null) return;
    await store.applyCorrection(
      gameId,
      CaptureHandle(
          turnOrdinal: turnOrdinal, dartInTurnOrdinal: dartInTurnOrdinal),
      [CorrectedDart(x: 0, y: 0, segment: segment)],
    );
  }

  /// Partial capture-mode (#457): save a NEW corrected capture at correction
  /// time. Used when nothing was persisted at emission, so there is no sidecar
  /// for [applyDartCorrection] to rewrite — instead we store the current [frame]
  /// + [bytes] already flagged `was_corrected` with the corrected [segment].
  /// `trigger: auto` (the dart was auto-detected; the correction is separate
  /// metadata). No-op without a capture store.
  ///
  /// Keyed by a monotonic per-session correction sequence (`t<turn>-c<seq>`),
  /// NOT `(turn, dart)`: the overlay's turn proxy doesn't track the game's
  /// internal turn advances, so a `(turn, dart)` key collides across real turns
  /// and `save` overwrites — every correction must yield its own frame (#468
  /// follow-up). [turnOrdinal] is kept only as a label/context on the key.
  Future<void> persistCorrectedCapture({
    required DetectionFrame frame,
    required Uint8List bytes,
    required int turnOrdinal,
    required String gameId,
    required String segment,
  }) async {
    final store = _captureStore;
    if (store == null) return;
    _correctionSequence += 1;
    final capture =
        _Capture(bytes: bytes, space: FrameSpace.raw, width: 0, height: 0);
    final record = _recordFor(
      frame,
      gameId,
      CaptureHandle.corrected(
          turnOrdinal: turnOrdinal, sequence: _correctionSequence),
      capture,
      trigger: CaptureTrigger.auto,
    ).withCorrection([CorrectedDart(x: 0, y: 0, segment: segment)]);
    await store.save(record, bytes);
    _countPersisted();
  }

  /// Manual-entry capture (#537): the user typed [segment] for a dart the model
  /// missed (empty-slot entry). Stores the current [frame] + [bytes] as a
  /// labelled mistake — `trigger: manual` (user-initiated, like the force-capture
  /// button) AND `was_corrected: true` with [segment] as ground truth — so the
  /// probe reads it as a labelled missed-detection and it lands in both the
  /// "all" and "mistakes only" datasets. Keyed by the manual sequence
  /// (`t<turn>-m<seq>`), shared with the force-capture button (the segment-bearing
  /// `corrected_darts` is what distinguishes a labelled entry from an unlabelled
  /// button press). No-op without a capture store.
  Future<void> persistManualEntry(
    DetectionFrame frame,
    Uint8List bytes, {
    required int turnOrdinal,
    required String gameId,
    required String segment,
  }) async {
    final store = _captureStore;
    if (store == null) return;
    _manualSequence += 1;
    final capture =
        _Capture(bytes: bytes, space: FrameSpace.raw, width: 0, height: 0);
    final record = _recordFor(
      frame,
      gameId,
      CaptureHandle.manual(turnOrdinal: turnOrdinal, sequence: _manualSequence),
      capture,
      trigger: CaptureTrigger.manual,
    ).withCorrection([CorrectedDart(x: 0, y: 0, segment: segment)]);
    await store.save(record, bytes);
    _countPersisted();
  }

  Future<void> dispose() async {
    await _flushRecording();
  }

  /// Persist the recorded session trace (#490), then prune to the retention cap.
  /// Best-effort + guarded: a failed write must never disrupt teardown or
  /// scoring. No-op when recording is off or nothing was recorded.
  Future<void> _flushRecording() async {
    final store = _recordingStore;
    final id = _recordingSessionId;
    final recorder = _recorder;
    if (store == null || id == null || recorder == null) return;
    if (recorder.frameCount == 0) return;
    try {
      await store.save(id, recorder.build());
      await store.enforceRetention(keepLast: _sessionRetention);
    } catch (_) {
      // Swallow: recording is a debugging aid, never a scoring dependency.
    }
  }

  CaptureRecord _recordFor(DetectionFrame frame, String gameId,
          CaptureHandle handle, _Capture capture,
          {required CaptureTrigger trigger,
          List<OccludedDart> occludedDarts = const []}) =>
      CaptureRecord(
        trigger: trigger,
        occludedDarts: occludedDarts,
        // Record the model's real per-detection confidence, index-aligned with
        // the dart candidates (carried through DetectionFrame, #501). Falls
        // back to 1.0 only for synthetic frames that omit dartConfidences.
        predictedDarts: [
          for (var i = 0; i < frame.dartCandidates.length; i++)
            PredictedDart(
              x: frame.dartCandidates[i].x,
              y: frame.dartCandidates[i].y,
              conf: frame.dartConfidences.length == frame.dartCandidates.length
                  ? frame.dartConfidences[i]
                  : 1.0,
            )
        ],
        calPoints: frame.calPoints,
        modelVersion: _modelVersion,
        gameId: gameId,
        handle: handle,
        timestamp: DateTime.now(),
        frameSpace: capture.space,
        frameWidth: capture.width,
        frameHeight: capture.height,
        // Stamp every capture path (emitted / manual / corrected / manual-entry
        // all funnel through here) with whether THIS frame had the full 4-marker
        // calibration — so the probe can single out unsupported-config frames.
        uncalibrated: !frame.hasCalibration,
      );

  /// Build the emission list from the tracker's newly-confirmed darts (#572):
  /// each carries its segment plus the normalised canonical impact position.
  /// `TrackedDart.boardPosition` is already in the canonical centre=0/radius=1
  /// frame, so [normaliseDartPosition] only applies the noise guard (null past
  /// [kDartNoiseRadius]).
  static List<EmittedDart> _emittedFrom(List<TrackedDart> newDarts) => [
        for (final d in newDarts)
          () {
            final pos = normaliseDartPosition(d.boardPosition);
            return EmittedDart(score: d.score, x: pos?.x, y: pos?.y);
          }()
      ];
}

/// The bytes to persist for a capture plus the sidecar metadata describing
/// their coordinate space and pixel dims.
class _Capture {
  final Uint8List bytes;
  final FrameSpace space;
  final int width;
  final int height;
  const _Capture({
    required this.bytes,
    required this.space,
    required this.width,
    required this.height,
  });
}
