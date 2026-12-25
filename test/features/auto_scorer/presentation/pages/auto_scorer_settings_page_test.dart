import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/data/model_update/model_update_service.dart';
import 'package:dart_lodge/features/auto_scorer/domain/detection/dart_detector.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_record.dart';
import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/model_update/resolved_model.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/board_clear_wait.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/session_recording_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/pages/auto_scorer_settings_page.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/capture_count_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/clear_recordings_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/data_collection_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/model_update_provider.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Riverpod 3 exports the override type from misc.dart, matching
// game_heatmap_section_widget_test.dart.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The page reads the capture store on export-tap and, for the contribution
// tile (#742), through `captureCountProvider` — which tests override, so the
// page still pumps cleanly against mock SharedPreferences. Covers the #457
// capture-mode control; the live camera/capture path stays device-only.
/// Reports a fixed status so the model-update tile can be pumped without the
/// on-device OTA service. `isSupported` must be true or the tile is hidden.
class _FakeModelUpdateService implements ModelUpdateService {
  _FakeModelUpdateService(this._status);
  final ModelUpdateStatus _status;

  @override
  bool get isSupported => true;

  @override
  ModelUpdateStatus get status => _status;

  @override
  Future<ModelUpdateStatus> restingStatus() async => _status;

  @override
  Future<ResolvedModel> resolve() async => const ResolvedModel(
        path: kAutoScorerModelAsset,
        version: kAutoScorerModelVersion,
        origin: ModelOrigin.bundled,
      );

  @override
  Future<void> checkAndStage() async {}

  @override
  Future<void> quarantine(String version, {bool remember = true}) async {}
}

/// Stands in for the web stubs (#377 §8): a store that can never hold anything.
/// Only [isSupported] is exercised — the page reads nothing else while it is
/// false, which is the point of #790.
class _UnsupportedCaptureStore implements CaptureStore {
  @override
  bool get isSupported => false;
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A store that exists but cannot be read — the disk failure behind #790's
/// first point. Exercises the real `captureCountProvider`, not a stub of it.
class _UnreadableCaptureStore implements CaptureStore {
  @override
  bool get isSupported => true;
  @override
  Future<List<CaptureRecord>> list() async =>
      throw Exception('store unreadable');
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _UnsupportedTraceStore implements SessionTraceStore {
  @override
  bool get isSupported => false;
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A store holding [count] frames. The page only lists it; the delete itself
/// goes through `clearRecordingsProvider`, which the tests override.
class _CaptureStoreWith implements CaptureStore {
  _CaptureStoreWith(this.count);
  final int count;
  @override
  bool get isSupported => true;
  @override
  Future<List<CaptureRecord>> list() async =>
      List.generate(count, (_) => _record);
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final CaptureRecord _record = _FakeRecord();

class _FakeRecord implements CaptureRecord {
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _TraceStoreWith implements SessionTraceStore {
  _TraceStoreWith(this.count);
  final int count;
  @override
  bool get isSupported => true;
  @override
  Future<List<String>> list() async => List.generate(count, (i) => 's$i');
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pump(WidgetTester tester,
      {int? captureCount,
      bool realCaptureCount = false,
      List<Override> extraOverrides = const [],
      Size size = const Size(1080, 3000),
      double scale = 1,
      Locale? locale}) async {
    // Tall viewport so the whole settings list fits without scrolling — the
    // controls below the fold (capture-mode, toggles) stay tappable.
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          // The real provider opens the on-device capture store; give the tile
          // a number instead of a plugin.
          if (!realCaptureCount)
            captureCountProvider.overrideWith((ref) async => captureCount ?? 0),
          ...extraOverrides,
        ],
        child: MaterialApp(
      theme: AppTheme.dark(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: child!,
      ),
      home: const AutoScorerSettingsPage(),
    )));
    await tester.pumpAndSettle();
  }

  SegmentedChoiceWidget<CaptureMode> modeButton(WidgetTester tester) =>
      tester.widget<SegmentedChoiceWidget<CaptureMode>>(
          find.byType(SegmentedChoiceWidget<CaptureMode>));

  testWidgets('capture-mode defaults to Mistakes only and switches to All',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_collect_training_data': true});
    await pump(tester);

    expect(modeButton(tester).selected, CaptureMode.partial);
    expect(modeButton(tester).onSelected, isNotNull);

    // The control sits below the fold on the test viewport; scroll it in first.
    await tester.ensureVisible(find.text('All'));
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(modeButton(tester).selected, CaptureMode.all);
  });

  // Every board (X01, Cricket, Count-Up and the practice drills) is
  // camera-first when auto-scoring is on, so the toggle must not name a
  // subset of games. The camera assist is always labelled beta.
  testWidgets('use-auto-scoring subtitle covers every game and keeps beta',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester);

    final tile = find.widgetWithText(SwitchListTile, 'Use auto-scoring');
    expect(tile, findsOneWidget);
    expect(
        find.descendant(
            of: tile,
            matching: find.text(
                'Camera-assisted dart entry in every game and practice drill (beta).')),
        findsOneWidget);
    expect(find.textContaining('X01 and Cricket'), findsNothing);
  });

  testWidgets('single record toggle defaults off and enables capture when on',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester);

    final tile =
        find.widgetWithText(SwitchListTile, 'Record for debugging & training');
    expect(tile, findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    // While recording is off, the capture-mode control is disabled.
    expect(modeButton(tester).onSelected, isNull);

    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    // Enabling recording turns data collection on, so capture-mode is now live.
    expect(modeButton(tester).onSelected, isNotNull);
  });

  testWidgets('shows a single export tile (no separate session export)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester);
    expect(find.text('Export recordings'), findsOneWidget);
    expect(find.text('Export latest recording'), findsNothing);
    expect(find.text('Export training data'), findsNothing);
  });

  testWidgets('capture-mode is disabled when recording is off', (tester) async {
    SharedPreferences.setMockInitialValues({}); // recording off (default)
    await pump(tester);

    expect(modeButton(tester).onSelected, isNull);
  });

  testWidgets('the contribution tile shows the stored training-photo total',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_collect_training_data': true});
    await pump(tester, captureCount: 12);

    expect(find.text('Your contribution'), findsOneWidget);
    expect(find.text('12 training photos on this device'), findsOneWidget);
  });

  testWidgets('the contribution tile reads sensibly with nothing stored',
      (tester) async {
    SharedPreferences.setMockInitialValues(const {});
    await pump(tester, captureCount: 0);

    expect(find.text('No training photos on this device yet'), findsOneWidget);
  });

  // #782: every failure path used to leave the status at upToDate, so a dead
  // network or a 404 read as "Up to date" in this row while the note under it
  // promised that retrained models arrive on their own.
  testWidgets('the model tile says so when the last check failed',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester, extraOverrides: [
      modelUpdateServiceProvider.overrideWith(
          (ref) async => _FakeModelUpdateService(
              ModelUpdateStatus.checkFailed)),
    ]);

    expect(find.textContaining('Last check failed'), findsOneWidget);
    expect(find.textContaining('Up to date'), findsNothing);
  });

  // #785: the row had promised this update, so it must not fall back to a
  // reassuring label once the model is discarded.
  testWidgets('the model tile says so when an update was discarded',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(tester, extraOverrides: [
      modelUpdateServiceProvider.overrideWith((ref) async =>
          _FakeModelUpdateService(ModelUpdateStatus.updateRejected)),
    ]);

    expect(find.textContaining('Update could not be used'), findsOneWidget);
    expect(find.textContaining('Up to date'), findsNothing);
    expect(find.textContaining('Update ready'), findsNothing);
  });

  // #790 — four rows on this page stated something they had not verified.

  testWidgets('a failed store read is not dressed up as a count in progress',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_collect_training_data': true});
    await pump(tester, realCaptureCount: true, extraOverrides: [
      captureStoreProvider.overrideWith((ref) async => _UnreadableCaptureStore()),
    ]);

    expect(find.text("Couldn't read the photos stored on this device."),
        findsOneWidget);
    // "Counting…" never resolves, so it must not be the resting state of a
    // failure — that is what left the player waiting for a number.
    expect(find.text('Counting…'), findsNothing);
  });

  testWidgets('capture-mode names no mode while nothing is being captured',
      (tester) async {
    SharedPreferences.setMockInitialValues(const {}); // collection off
    await pump(tester);

    // Disabled AND unselected: greying it out alone still answered "we capture
    // your mistakes" when the honest answer is "nothing".
    expect(modeButton(tester).onSelected, isNull);
    expect(modeButton(tester).selected, isNull);
  });

  // The current option stays tappable: a second tap confirms it.
  testWidgets('re-tapping the current capture mode keeps it, without throwing',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_collect_training_data': true});
    await pump(tester);
    expect(modeButton(tester).selected, CaptureMode.partial);

    await tester.ensureVisible(find.text('Mistakes only'));
    await tester.tap(find.text('Mistakes only'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(modeButton(tester).selected, CaptureMode.partial);
  });

  testWidgets('capture-mode names its mode again once collection is on',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_collect_training_data': true});
    await pump(tester);

    expect(modeButton(tester).selected, CaptureMode.partial);
  });

  testWidgets('the record toggle owns up when only one pipeline is on',
      (tester) async {
    // A pre-#686 install: the two opt-ins were separate controls, so one can be
    // on alone. The unified switch then claims both behaviours.
    SharedPreferences.setMockInitialValues({
      'auto_scorer_record_sessions': true,
      'auto_scorer_collect_training_data': false,
    });
    await pump(tester);

    expect(find.textContaining('Partly on:'), findsOneWidget);
  });

  testWidgets('the record toggle makes its full claim when both agree',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'auto_scorer_record_sessions': true,
      'auto_scorer_collect_training_data': true,
    });
    await pump(tester);

    expect(find.textContaining('Partly on:'), findsNothing);
    expect(find.textContaining('Store board photos'), findsOneWidget);
  });

  testWidgets('says so when auto-scoring is off', (tester) async {
    SharedPreferences.setMockInitialValues({'auto_scorer_use': false});
    await pump(tester);
    expect(find.textContaining('Auto-scoring is off.'), findsOneWidget);
  });

  testWidgets('stays quiet about the master switch when it is on',
      (tester) async {
    SharedPreferences.setMockInitialValues({'auto_scorer_use': true});
    await pump(tester);
    expect(find.textContaining('Auto-scoring is off.'), findsNothing);
  });

  testWidgets('the export says so when the store cannot be read',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_collect_training_data': true});
    await pump(tester, extraOverrides: [
      captureStoreProvider
          .overrideWith((ref) async => _UnreadableCaptureStore()),
    ]);

    await tester.ensureVisible(find.text('Export recordings'));
    await tester.tap(find.text('Export recordings'));
    await tester.pumpAndSettle();

    // The read used to throw out of the handler as an unhandled async error:
    // no snackbar, no progress, the tap simply did nothing.
    expect(tester.takeException(), isNull);
    expect(find.text('Export failed. Please try again.'), findsOneWidget);
  });

  testWidgets('offers no recording, counter or export without a store',
      (tester) async {
    SharedPreferences.setMockInitialValues(const {});
    await pump(tester, extraOverrides: [
      captureStoreProvider.overrideWith((ref) async => _UnsupportedCaptureStore()),
      sessionTraceStoreProvider
          .overrideWith((ref) async => _UnsupportedTraceStore()),
    ]);

    // On web both stores are no-op stubs, so the whole block promised an
    // on-device archive that could never exist.
    expect(find.text('Record for debugging & training'), findsNothing);
    expect(find.text('Your contribution'), findsNothing);
    expect(find.text('Export recordings'), findsNothing);
    // The detection controls below it are unaffected — they tune the live
    // camera, which does not need a store.
    expect(find.textContaining('Calibration confidence'), findsOneWidget);
    // So is the community link: it only opens a page.
    expect(find.text('Auto-scoring: status and news (beta)'), findsOneWidget);
    // ...and the master-switch notice must not point at an export and a counter
    // that this very gating just removed from the page.
    expect(find.textContaining('export'), findsNothing);
  });

  testWidgets('links the community page, labelled beta', (tester) async {
    SharedPreferences.setMockInitialValues(const {});
    await pump(tester);
    expect(find.text('Auto-scoring: status and news (beta)'), findsOneWidget);
    expect(find.textContaining('how to reach the project'), findsOneWidget);
  });

  SegmentedChoiceWidget<BoardClearWait> clearWaitButton(WidgetTester tester) =>
      tester.widget<SegmentedChoiceWidget<BoardClearWait>>(
          find.byType(SegmentedChoiceWidget<BoardClearWait>));

  testWidgets('board-clear wait names no preset while auto-advance is off',
      (tester) async {
    SharedPreferences.setMockInitialValues(const {}); // auto-advance off
    await pump(tester);

    expect(clearWaitButton(tester).onSelected, isNull);
    expect(clearWaitButton(tester).selected, isNull);
  });

  testWidgets('board-clear wait defaults to Normal and switches to Fast (#800)',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_auto_advance_on_clear': true});
    await pump(tester);

    expect(clearWaitButton(tester).selected, BoardClearWait.normal);
    expect(clearWaitButton(tester).onSelected, isNotNull);

    await tester.ensureVisible(find.text('Fast'));
    await tester.tap(find.text('Fast'));
    await tester.pumpAndSettle();

    expect(clearWaitButton(tester).selected, BoardClearWait.fast);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('auto_scorer_board_clear_wait'), 'fast');
  });

  testWidgets('re-tapping the current board-clear wait keeps it',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auto_scorer_auto_advance_on_clear': true});
    await pump(tester);

    await tester.ensureVisible(find.text('Normal'));
    await tester.tap(find.text('Normal'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(clearWaitButton(tester).selected, BoardClearWait.normal);
  });

  testWidgets('a confidence shows its value and follows the slider',
      (tester) async {
    SharedPreferences.setMockInitialValues(const {});
    await pump(tester);
    expect(find.text('25%'), findsNWidgets(2));

    await tester.tap(find.byType(Slider).first); // the middle of the track
    await tester.pumpAndSettle();

    expect(find.text('25%'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble('auto_scorer_cal_confidence');
    expect(find.text('${(saved! * 100).round()}%'), findsOneWidget);
  });

  testWidgets('holds on a small phone at 1.4x text in every language',
      (tester) async {
    for (final locale in kSupportedLocales) {
      SharedPreferences.setMockInitialValues(const {});
      await pump(
        tester,
        extraOverrides: [
          modelUpdateServiceProvider.overrideWith((ref) async =>
              _FakeModelUpdateService(ModelUpdateStatus.upToDate)),
        ],
        size: const Size(360, 5000),
        scale: 1.4,
        locale: locale,
      );
      expect(tester.takeException(), isNull, reason: '$locale');
      expect(find.text(lookupAppLocalizations(locale).autoScorerModelTitle),
          findsOneWidget);
    }
  });

  group('Delete recordings', () {
    Future<List<int>> pumpWith(WidgetTester tester,
        {int frames = 0,
        int sessions = 0,
        CaptureStore? captureStore,
        Future<void> Function()? clear}) async {
      final calls = <int>[];
      SharedPreferences.setMockInitialValues(const {});
      await pump(tester, extraOverrides: [
        captureStoreProvider.overrideWith(
            (ref) async => captureStore ?? _CaptureStoreWith(frames)),
        sessionTraceStoreProvider
            .overrideWith((ref) async => _TraceStoreWith(sessions)),
        clearRecordingsProvider.overrideWithValue(
            clear ?? () async => calls.add(1)),
      ]);
      await tester.ensureVisible(find.text('Delete recordings'));
      await tester.tap(find.text('Delete recordings'));
      await tester.pumpAndSettle();
      return calls;
    }

    testWidgets('is hidden without a store', (tester) async {
      SharedPreferences.setMockInitialValues(const {});
      await pump(tester, extraOverrides: [
        captureStoreProvider
            .overrideWith((ref) async => _UnsupportedCaptureStore()),
        sessionTraceStoreProvider
            .overrideWith((ref) async => _UnsupportedTraceStore()),
      ]);
      expect(find.text('Delete recordings'), findsNothing);
    });

    testWidgets('says so when there is nothing to delete', (tester) async {
      final calls = await pumpWith(tester);
      expect(find.text('Nothing to delete.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      // Still runs once, without a dialog: a shared-then-cleared export
      // leaves its zip behind, and only the clear removes it.
      expect(calls, [1]);
    });

    testWidgets('Cancel deletes nothing', (tester) async {
      final calls = await pumpWith(tester, frames: 3, sessions: 1);
      expect(
          find.text('Delete 3 frames and 1 session from this device? '
              'This cannot be undone.'),
          findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    });

    testWidgets('Delete clears the recordings and confirms it',
        (tester) async {
      final calls = await pumpWith(tester, frames: 1, sessions: 2);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(calls, [1]);
      expect(find.text('Recordings deleted'), findsOneWidget);
    });

    testWidgets('an unreadable store is reported, not thrown',
        (tester) async {
      final calls =
          await pumpWith(tester, captureStore: _UnreadableCaptureStore());
      expect(tester.takeException(), isNull);
      expect(find.text('Could not delete the recordings. Please try again.'),
          findsOneWidget);
      expect(calls, isEmpty);
    });

    testWidgets('a failed delete is reported, not thrown', (tester) async {
      await pumpWith(tester,
          frames: 1, clear: () async => throw Exception('disk'));
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Could not delete the recordings. Please try again.'),
          findsOneWidget);
    });
  });
}
