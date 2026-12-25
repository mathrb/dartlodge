import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/feedback/community_link.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/providers/auto_scorer_providers.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_record.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_bundle.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/board_clear_wait.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace_store.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/auto_advance_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/board_clear_wait_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/capture_count_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/clear_recordings_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/data_collection_provider.dart';
import 'package:dart_lodge/features/auto_scorer/data/model_update/model_update_service.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/detection_thresholds_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/model_update_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/pre_send_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/session_recording_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/technical_display_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_pre_send_view.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_setup_tips_view.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/app_dialog_widget.dart';
import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';
import 'package:dart_lodge/core/widgets/setting_group_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Web-guarded share helpers (no-op stubs on web).
import 'package:dart_lodge/features/auto_scorer/data/capture/capture_stub.dart'
    if (dart.library.io) 'package:dart_lodge/features/auto_scorer/data/capture/capture_io.dart';

/// Auto-scoring settings (#382 §5.1 + #381 §6, streamlined in #686): the
/// "use auto-scoring" opt-in, a single "Record for debugging & training" toggle
/// (drives both the session-trace and training-photo pipelines), the unified
/// export, and the detection thresholds. Lives in the auto_scorer feature; the
/// main Settings page links here by route, so neither feature imports the other.
class AutoScorerSettingsPage extends ConsumerStatefulWidget {
  const AutoScorerSettingsPage({super.key});

  @override
  ConsumerState<AutoScorerSettingsPage> createState() =>
      _AutoScorerSettingsPageState();
}

class _AutoScorerSettingsPageState
    extends ConsumerState<AutoScorerSettingsPage> {
  // Inline export progress (#468). While exporting, the Export tile shows a
  // determinate bar (fraction of capture files + session bundles zipped) and
  // disables its tap.
  bool _exporting = false;
  double _exportProgress = 0;
  // True while "Delete recordings" runs, so a second tap cannot start another.
  bool _deleting = false;

  /// The single "Record" toggle (#686) drives both opt-ins together: the
  /// lightweight session trace and the board-photo training capture. Both
  /// pipelines still gate on their own provider, so this just keeps them in
  /// lockstep from one control.
  void _setRecording(bool enabled) {
    ref.read(sessionRecordingEnabledProvider.notifier).setEnabled(enabled);
    ref.read(dataCollectionEnabledProvider.notifier).setEnabled(enabled);
  }

  /// Status row for the out-of-band detection-model update channel (#715):
  /// active model version + state, with a "Check now" button. Hidden where OTA
  /// is unsupported (web/iOS) — the service reports `isSupported == false`.
  Widget _buildModelUpdateTile(AppLocalizations l10n) {
    final supported =
        ref.watch(modelUpdateServiceProvider).value?.isSupported ?? false;
    if (!supported) return const SizedBox.shrink();
    final version = ref.watch(resolvedModelProvider).value?.version ?? '…';
    final status =
        ref.watch(modelUpdateControllerProvider).value ??
            ModelUpdateStatus.upToDate;
    final downloading = status == ModelUpdateStatus.downloading;
    return ListTile(
      title: Text(l10n.autoScorerModelTitle),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.autoScorerModelStatus(version, _modelStateLabel(l10n, status)),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          // Closes the loop the aim-view panel describes (#743, S2.5): this
          // tile is where a retrained model actually lands, so it repeats — in
          // the fewest words — that nothing is learned on the phone.
          Text(l10n.autoScorerModelLoopNote),
        ],
      ),
      trailing: downloading
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : OutlinedButton(
              onPressed: () =>
                  ref.read(modelUpdateControllerProvider.notifier).checkNow(),
              child: Text(l10n.autoScorerModelCheckNow),
            ),
    );
  }

  /// Human-readable zip size for the pre-send screen (#744). Photos put an
  /// export in the megabytes, but an export of recorded sessions alone is a
  /// handful of JSON files — small enough to read as "0 MB" without the kB
  /// step.
  String _formatBytes(AppLocalizations l10n, int bytes) {
    const kb = 1024;
    const mb = kb * 1024;
    if (bytes < mb) {
      return l10n
          .autoScorerSizeKb(StatFormatter.fmtDouble(bytes / kb, decimals: 0));
    }
    final inMb = bytes / mb;
    return inMb >= 1024
        ? l10n.autoScorerSizeGb(StatFormatter.fmtDouble(inMb / 1024))
        : l10n.autoScorerSizeMb(StatFormatter.fmtDouble(inMb));
  }

  String _modelStateLabel(AppLocalizations l10n, ModelUpdateStatus status) {
    switch (status) {
      case ModelUpdateStatus.upToDate:
        return l10n.autoScorerModelUpToDate;
      case ModelUpdateStatus.downloading:
        return l10n.autoScorerModelDownloading;
      case ModelUpdateStatus.updateReady:
        return l10n.autoScorerModelUpdateReady;
      case ModelUpdateStatus.checkFailed:
        return l10n.autoScorerModelCheckFailed;
      case ModelUpdateStatus.updateRejected:
        return l10n.autoScorerModelRejected;
    }
  }

  @override
  Widget build(BuildContext context) {
    final useAuto = ref.watch(autoScoringEnabledProvider);
    final autoAdvance = ref.watch(autoAdvanceOnClearEnabledProvider);
    final autoAdvanceOn = autoAdvance.value ?? false;
    final clearWait = ref.watch(boardClearWaitSettingProvider);
    final recordSessions = ref.watch(sessionRecordingEnabledProvider);
    final collect = ref.watch(dataCollectionEnabledProvider);
    final captureMode = ref.watch(captureModeSettingProvider);
    final collectOn = collect.value ?? false;
    final recordSessionsOn = recordSessions.value ?? false;
    // The single "Record" toggle (#686) reflects either underlying opt-in being
    // on, and drives both together via _setRecording.
    final recordingOn = collectOn || recordSessionsOn;
    // ...but they are independent preferences, and an install that predates the
    // unified toggle can hold only one of them. The switch then claims both
    // behaviours while half of them run, so say so rather than let the ON state
    // overstate it (#790). Unreachable from a fresh install — _setRecording
    // always writes the pair.
    //
    // Only ever claimed off two RESOLVED preferences: `.value ?? false` reads a
    // still-loading or errored provider as "off", which would raise the alarming
    // subtitle on a staggered load, or permanently if one read fails — the exact
    // kind of unverified assertion this page is being cleaned of.
    final recordingPartial = collect.hasValue &&
        recordSessions.hasValue &&
        collectOn != recordSessionsOn;
    final recordingBusy = collect.isLoading || recordSessions.isLoading;
    // Both pipelines write through a store that is a no-op stub on web (#377
    // §8). Offering the toggle, the counter and the export there would promise
    // an on-device archive that can never exist, so the whole block is hidden
    // once we know neither store can hold anything. `null` while the stores
    // open — the block stays up so it never flickers away on a real device.
    final captureSupported = ref.watch(captureStoreProvider).value?.isSupported;
    final traceSupported =
        ref.watch(sessionTraceStoreProvider).value?.isSupported;
    final storageUnavailable =
        captureSupported == false && traceSupported == false;
    final calConf = ref.watch(autoScorerCalConfidenceProvider);
    final dartConf = ref.watch(autoScorerDartConfidenceProvider);
    final technical = ref.watch(autoScorerTechnicalDisplayProvider);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.settings),
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(l10n.autoScorerTitle),
        ),
      ),
      // Rows, sliders and choices share one left edge in landscape.
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          children: [
            // Nothing below is hidden or disabled when auto-scoring is off (#790):
            // the export, the contribution counter and the clear prompt all act on
            // frames ALREADY on the device, and locking them behind the master
            // switch would strand that data. State the fact once instead, so the
            // live controls aren't read as "this is running right now".
            if (useAuto.value == false)
              _OffNotice(l10n.autoScorerDisabledNotice),
            SettingGroupWidget(
              divided: false,
              children: [
                // Camera setup tips first (#686): the first thing a new user
                // should read before turning auto-scoring on. Review-only: the
                // one-time prompt lives on the game-flow path.
                ListTile(
                  title: Text(l10n.autoScorerSetupTipsTile),
                  subtitle: Text(l10n.autoScorerSetupTipsTileSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          const AutoScorerSetupTipsView(reviewOnly: true),
                    ),
                  ),
                ),
                // Where camera assist stands and how to reach the project.
                // Outside the storage block below: it only opens a page, so every
                // platform gets it.
                ListTile(
                  title: Text(l10n.autoScorerCommunityTitle),
                  subtitle: Text(l10n.autoScorerCommunitySubtitle),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => openCommunityPage(context),
                ),
              ],
            ),
            SettingGroupWidget(
              children: [
                SwitchListTile(
                  title: Text(l10n.autoScorerUseTitle),
                  subtitle: Text(l10n.autoScorerUseSubtitle),
                  value: useAuto.value ?? false,
                  onChanged: useAuto.isLoading
                      ? null
                      : (v) => ref
                            .read(autoScoringEnabledProvider.notifier)
                            .setEnabled(v),
                ),
                _buildModelUpdateTile(l10n),
              ],
            ),
            SettingGroupWidget(
              children: [
                SwitchListTile(
                  title: Text(l10n.autoScorerAutoAdvanceTitle),
                  subtitle: Text(l10n.autoScorerAutoAdvanceSubtitle),
                  value: autoAdvance.value ?? false,
                  onChanged: autoAdvance.isLoading
                      ? null
                      : (v) => ref
                            .read(autoAdvanceOnClearEnabledProvider.notifier)
                            .setEnabled(v),
                ),
                // Board-clear wait (#800): how long the board must read empty
                // before auto-advance fires. Presets, not a slider, so nothing
                // goes below the #499-safe floor. Only governs auto-advance, so
                // with it off the control shows no selection rather than a wait
                // that is not in force (same reasoning as the capture mode, #790).
                _ChoiceRow<BoardClearWait>(
                  title: l10n.autoScorerClearWaitTitle,
                  subtitle: l10n.autoScorerClearWaitSubtitle,
                  values: const [
                    BoardClearWait.fast,
                    BoardClearWait.normal,
                    BoardClearWait.safe,
                  ],
                  labels: [
                    l10n.autoScorerClearWaitFast,
                    l10n.autoScorerClearWaitNormal,
                    l10n.autoScorerClearWaitSafe,
                  ],
                  selected: autoAdvanceOn
                      ? clearWait.value ?? BoardClearWait.normal
                      : null,
                  onSelected: !autoAdvanceOn || clearWait.isLoading
                      ? null
                      : (wait) => ref
                            .read(boardClearWaitSettingProvider.notifier)
                            .setWait(wait),
                ),
              ],
            ),
            if (!storageUnavailable)
              SettingGroupWidget(
                children: [
                  // Single "Record (debug)" opt-in (#686): one toggle drives BOTH
                  // the lightweight session trace (detections + game events, to
                  // replay a scoring bug off-device) AND the board-photo training
                  // capture (to improve detection). Off by default — we never
                  // silently store photos.
                  SwitchListTile(
                    title: Text(l10n.autoScorerRecordTitle),
                    subtitle: Text(
                      recordingPartial
                          ? l10n.autoScorerRecordPartial
                          : l10n.autoScorerRecordSubtitle,
                    ),
                    value: recordingOn,
                    onChanged: recordingBusy ? null : _setRecording,
                  ),
                  // Capture mode (#457): "All" saves every detected dart;
                  // "Mistakes only" saves just the frames you correct (the
                  // model's errors), so the dataset isn't flooded with
                  // easy/correct examples. With collection off this policy
                  // governs nothing, so it shows no selection rather than naming
                  // a mode that is not in force (#790) — greying it out alone
                  // still answered "we capture your mistakes" when the answer is
                  // "nothing".
                  _ChoiceRow<CaptureMode>(
                    title: l10n.autoScorerCaptureModeTitle,
                    values: const [CaptureMode.all, CaptureMode.partial],
                    labels: [
                      l10n.autoScorerCaptureModeAll,
                      l10n.autoScorerCaptureModeMistakes,
                    ],
                    selected: collectOn
                        ? captureMode.value ?? CaptureMode.partial
                        : null,
                    onSelected: !collectOn || captureMode.isLoading
                        ? null
                        : (mode) => ref
                              .read(captureModeSettingProvider.notifier)
                              .setMode(mode),
                  ),
                  // Your contribution (#742): the in-game counter answers "did
                  // that one land?", this answers "how much have I contributed?"
                  // — the real total on the device, across sessions. Read once
                  // per visit (a directory listing), never on the capture path.
                  ListTile(
                    title: Text(l10n.autoScorerContributionsTitle),
                    subtitle: Text(
                      ref.watch(captureCountProvider).when(
                        // Null = the store could not be read (#790). Never block
                        // the page on it, but don't dress the failure as a count
                        // still running either: "Counting…" never resolves, so
                        // the player waits for a number that is not coming.
                        data: (n) => n == null
                            ? l10n.autoScorerContributionsUnavailable
                            : l10n.autoScorerContributionsSubtitle(n),
                        loading: () => l10n.autoScorerContributionsLoading,
                        error: (_, _) =>
                            l10n.autoScorerContributionsUnavailable,
                      ),
                    ),
                  ),
                  ListTile(
                    title: Text(l10n.autoScorerExportTitle),
                    subtitle: _exporting
                        ? Padding(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.space2,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                LinearProgressIndicator(value: _exportProgress),
                                const SizedBox(height: AppSpacing.space1),
                                Text(
                                  l10n.autoScorerExportProgress(
                                    StatFormatter.fmtPct(
                                      _exportProgress,
                                      decimals: 0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Text(l10n.autoScorerExportSubtitle),
                    trailing: _exporting ? null : const Icon(Icons.ios_share),
                    onTap: _exporting ? null : () => _export(context),
                  ),
                  // A delete route that does not go through a share first:
                  // Export's clear prompt only shows after the share sheet, so
                  // without this the recordings could only be removed by sharing
                  // them or uninstalling.
                  ListTile(
                    title: Text(l10n.autoScorerDeleteRecordingsTitle),
                    subtitle: Text(l10n.autoScorerDeleteRecordingsSubtitle),
                    trailing: const Icon(Icons.delete_outline),
                    enabled: !_exporting && !_deleting,
                    onTap: () => _deleteRecordings(context),
                  ),
                ],
              ),
            SettingGroupWidget(
              children: [
                // Detection thresholds (#377 §3). The model's recall is measured
                // at a near-zero eval threshold, so a lower operating threshold
                // recovers borderline cal points / darts; expose both so they can
                // be tuned against the calibration overlay's per-cal confidence
                // readout. The help (#686 4a) orients a non-expert before they
                // touch the sliders, as the recall/false-positive trade-off.
                ListTile(
                  title: Text(l10n.autoScorerThresholdsTitle),
                  subtitle: Text(l10n.autoScorerThresholdsHelp),
                ),
                _ConfidenceSlider(
                  label: l10n.autoScorerCalConfidenceLabel,
                  value: calConf.value ?? kDefaultConfidence,
                  enabled: !calConf.isLoading,
                  onChanged: (v) =>
                      ref.read(autoScorerCalConfidenceProvider.notifier).set(v),
                ),
                _ConfidenceSlider(
                  label: l10n.autoScorerDartConfidenceLabel,
                  value: dartConf.value ?? kDefaultConfidence,
                  enabled: !dartConf.isLoading,
                  onChanged: (v) =>
                      ref.read(autoScorerDartConfidenceProvider.notifier).set(v),
                ),
                // Technical display (#738): the plugin paints its own boxes
                // labelled with the raw class name and confidence (`cal1 82.4`),
                // which is debugging output, not something a player should read on
                // top of their board. Off by default; grouped here with the other
                // detection-tuning controls because it is what you turn on to see
                // what the sliders are doing.
                SwitchListTile(
                  title: Text(l10n.autoScorerTechnicalDisplayTitle),
                  subtitle: Text(l10n.autoScorerTechnicalDisplaySubtitle),
                  value: technical.value ?? false,
                  onChanged: technical.isLoading
                      ? null
                      : (v) => ref
                            .read(autoScorerTechnicalDisplayProvider.notifier)
                            .setEnabled(v),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.space4),
          ],
        ),
      ),
    );
  }

  /// Single export (#686): one `dartlodge-export-*.zip` holding the captured
  /// training frames (flat at the root — unchanged ingest contract) plus every
  /// recorded session as a self-contained bundle under `sessions/` (detection
  /// trace + correlated game events + game/competitors). Then offer to clear
  /// both stores.
  Future<void> _export(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final store = await ref.read(captureStoreProvider.future);
    if (!store.isSupported) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerExportUnavailable)));
      return;
    }
    // Reading the two stores is disk I/O and can fail exactly the way the
    // contribution counter now reports (#790). Without this the tap threw out
    // of here as an unhandled async error: no snackbar, no progress, nothing —
    // the one row left on this page that silently did nothing.
    late final List<CaptureRecord> captures;
    late final SessionTraceStore sessionStore;
    final sessionFiles = <({String archivePath, String content})>[];
    try {
      captures = await store.list();

      // Bundle each recorded session into an in-memory JSON under sessions/.
      sessionStore = await ref.read(sessionTraceStoreProvider.future);
      if (sessionStore.isSupported) {
        final ids = await sessionStore.list();
        final gameRepo = ref.read(gameRepositoryProvider);
        final eventRepo = ref.read(gameEventRepositoryProvider);
        for (final id in ids) {
          final trace = await sessionStore.read(id);
          if (trace == null) continue;
          final gameId = trace.header.gameId;
          final game = await gameRepo.getGame(gameId);
          if (game == null) continue; // game pruned — skip, don't fail the export
          final events = await eventRepo.getEventsForGame(gameId);
          final competitors = await gameRepo.getCompetitors(gameId);
          final bundle = SessionBundle(
              trace: trace, events: events, game: game, competitors: competitors);
          sessionFiles.add(
              (archivePath: 'sessions/$id.json', content: bundle.toJsonString()));
        }
      }
    } catch (_) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerExportFailed)));
      return;
    }

    if (captures.isEmpty && sessionFiles.isEmpty) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerExportNothing)));
      return;
    }
    final frameCount = captures.length;
    final sessionCount = sessionFiles.length;
    final dest = await reserveExportZipPath();
    if (!mounted) return;
    setState(() {
      _exporting = true;
      _exportProgress = 0;
    });
    try {
      await store.writeExportZip(dest, extraFiles: sessionFiles,
          onProgress: (p) {
        if (mounted) setState(() => _exportProgress = p);
      });
    } catch (_) {
      // Streaming to disk can fail (e.g. storage full). Surface it rather than
      // letting it crash to a red screen — #468 wants the export to fail
      // gracefully with a message — and don't share a partial/missing zip.
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerExportFailed)));
      return;
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
    // Pre-send screen (#744): what is inside, what the photos actually show,
    // and the two-step route to the maintainer. Shown after the zip is written
    // so the size is the real one; skippable for a repeat sender, and skipping
    // lands exactly on the previous behaviour (straight to the share sheet).
    if (!mounted) return;
    // Await the pref rather than reading `.value`: this is the only place that
    // touches the provider, so on the first export of an app session it would
    // still be loading — and a repeat sender who opted out would be shown the
    // screen again anyway.
    final skipped = await ref.read(autoScorerPreSendSkippedProvider.future);
    if (!mounted) return;
    if (!skipped) {
      final bytes = await exportZipSizeBytes(dest);
      if (!mounted) return;
      final choice =
          await Navigator.of(context).push<PreSendChoice>(MaterialPageRoute(
        builder: (_) => AutoScorerPreSendView(
          photoCount: frameCount,
          sessionCount: sessionCount,
          sizeLabel: _formatBytes(l10n, bytes),
        ),
      ));
      if (!mounted) return;
      if (choice != null && choice.dontShowAgain) {
        await ref
            .read(autoScorerPreSendSkippedProvider.notifier)
            .setSkipped(true);
        if (!mounted) return;
      }
      // Backed out, or "Not now": nothing is shared and nothing is cleared —
      // the zip simply stays in the cache directory.
      if (choice == null || !choice.send) return;
    }
    await shareCaptureZipFile(dest);
    // The export zips everything stored, so re-exporting re-includes what was
    // already shared. Offer to clear after the share sheet closes so it doesn't
    // pile up / re-export. Prompt (not auto-clear) because the share result
    // isn't reliable on Android — a cancelled share shouldn't wipe data.
    if (!context.mounted) return;
    final clear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialogWidget(
        title: l10n.autoScorerClearTitle,
        content: l10n.autoScorerClearBody(frameCount, sessionCount),
        actions: [
          DialogAction(
            label: l10n.autoScorerClearKeep,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            autoClose: false,
          ),
          DialogAction(
            label: l10n.autoScorerClearConfirm,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            autoClose: false,
            isDestructive: true,
          ),
        ],
      ),
    );
    if (clear == true) {
      await store.clear();
      if (sessionStore.isSupported) await sessionStore.clear();
      // The contribution tile caches a listing — re-read it now that the store
      // is empty (#742). Guarded: the clears are awaited, and this page can be
      // popped while they run.
      if (mounted) ref.invalidate(captureCountProvider);
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerClearedToast)));
    }
  }

  /// "Delete recordings": removes the saved frames and sessions (and any
  /// unsent export zip) without exporting them first. Confirms with the counts;
  /// says so when there is nothing to delete.
  Future<void> _deleteRecordings(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    // Same disk reads as Export, and they fail the same way (#790): report it
    // rather than throw out of the tap.
    int frameCount;
    int sessionCount;
    try {
      final store = await ref.read(captureStoreProvider.future);
      final sessionStore = await ref.read(sessionTraceStoreProvider.future);
      frameCount = store.isSupported ? (await store.list()).length : 0;
      sessionCount =
          sessionStore.isSupported ? (await sessionStore.list()).length : 0;
    } catch (_) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerDeleteRecordingsFailed)));
      return;
    }
    if (frameCount == 0 && sessionCount == 0) {
      // No frames or sessions left, but an export that was shared and then
      // cleared still leaves its zip (a full copy of the frames) in the temp
      // dir. Remove it quietly; there is nothing to confirm.
      try {
        await ref.read(clearRecordingsProvider)();
      } catch (_) {
        // Best-effort: the stores are empty, only a leftover zip is at stake.
      }
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerDeleteRecordingsNothing)));
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialogWidget(
        title: l10n.autoScorerDeleteRecordingsDialogTitle,
        content: l10n.autoScorerDeleteRecordingsDialogBody(
          frameCount,
          sessionCount,
        ),
        actions: [
          DialogAction(
            label: l10n.commonCancel,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            autoClose: false,
          ),
          DialogAction(
            label: l10n.autoScorerDeleteRecordingsConfirm,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            isDestructive: true,
            autoClose: false,
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await ref.read(clearRecordingsProvider)();
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerDeleteRecordingsDone)));
    } catch (_) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.autoScorerDeleteRecordingsFailed)));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }
}

/// A 0.05–0.90 confidence slider that keeps the thumb responsive during a drag
/// (local state) and persists only on release (`onChangeEnd`), so we don't write
/// SharedPreferences on every pixel of movement.
class _ConfidenceSlider extends StatefulWidget {
  const _ConfidenceSlider({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  State<_ConfidenceSlider> createState() => _ConfidenceSliderState();
}

class _ConfidenceSliderState extends State<_ConfidenceSlider> {
  double? _dragValue;

  // Deliberately NOT nuanced while the preference loads (#790, audit point 4).
  // The title states a number the caller defaulted to, so for the frame or two
  // a SharedPreferences read takes it can name a value that is not the player's.
  // Reviewed and left as is: the window is never observed, and the same
  // `value ?? default` shape backs every other row on this page — spelling
  // "loading" into one control and not the rest would read as inconsistent for
  // no gain. The failure worth fixing was the one that never resolves (the
  // contribution row's error branch), not the one that resolves in a frame.

  @override
  Widget build(BuildContext context) {
    final value = _dragValue ?? widget.value;
    final style = Theme.of(context).textTheme.titleSmall;
    String percent(double v) => StatFormatter.fmtPct(v, decimals: 0);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.space4,
          AppSpacing.space2,
          AppSpacing.space4,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: AppSpacing.space4,
              children: [
                Expanded(child: Text(widget.label, style: style)),
                // The slider already reads its value out.
                ExcludeSemantics(child: Text(percent(value), style: style)),
              ],
            ),
            Slider(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.space3),
              value: value.clamp(0.05, 0.9),
              min: 0.05,
              max: 0.9,
              divisions: 17, // 0.05 steps
              semanticFormatterCallback: percent,
              onChanged: widget.enabled
                  ? (v) => setState(() => _dragValue = v)
                  : null,
              onChangeEnd: widget.enabled
                  ? (v) {
                      setState(() => _dragValue = null);
                      widget.onChanged(v);
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// A setting whose value is one of a few options: name, explanation, then the
/// segmented choice on its own line.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<T> values;
  final List<String> labels;
  final T? selected;
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.space4,
            0,
            AppSpacing.space4,
            AppSpacing.space2,
          ),
          child: SegmentedChoiceWidget<T>(
            values: values,
            labels: labels,
            selected: selected,
            onSelected: onSelected,
          ),
        ),
      ],
    );
  }
}

/// Tone block at the top of the page while auto-scoring is off.
class _OffNotice extends StatelessWidget {
  const _OffNotice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.space4,
        0,
        AppSpacing.space4,
        AppSpacing.space3,
      ),
      padding: const EdgeInsets.all(AppSpacing.space3),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.space3,
        children: [
          const Icon(Icons.info_outline, size: 20),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
