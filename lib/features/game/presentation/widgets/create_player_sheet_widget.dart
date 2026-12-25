import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/core/error/repository_exception.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/bottom_sheet_frame_widget.dart';
import 'package:dart_lodge/core/widgets/labeled_field_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Bottom sheet that creates a player without leaving the game setup.
class CreatePlayerSheetWidget extends ConsumerStatefulWidget {
  const CreatePlayerSheetWidget({required this.onPlayerCreated, super.key});

  final ValueChanged<String> onPlayerCreated;

  @override
  ConsumerState<CreatePlayerSheetWidget> createState() =>
      _CreatePlayerSheetWidgetState();
}

class _CreatePlayerSheetWidgetState
    extends ConsumerState<CreatePlayerSheetWidget> {
  final _nameController = TextEditingController();
  bool _isCreating = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _createPlayer() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).playersNameEmpty);
      return;
    }
    setState(() {
      _isCreating = true;
      _error = null;
    });
    try {
      // Use the core use-case provider directly: this is a one-shot create
      // with no form-state lifecycle, so going through CreatePlayerNotifier
      // would only add a cross-feature import. AllPlayers is a drift
      // `.watch()` stream — drift surfaces the insert automatically, so no
      // manual `ref.invalidate(allPlayersProvider)` here.
      final player =
          await ref.read(createPlayerUseCaseProvider).call(name);
      if (mounted) {
        widget.onPlayerCreated(player.playerId);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCreating = false;
          _error = e is RepositoryException ? e.message : e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: BottomSheetFrameWidget(
        title: l10n.playersNewPlayer,
        // The button scrolls with the field: on a phone held sideways, the
        // keyboard leaves no room for a fixed one.
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.space5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The label above names the field for screen readers too.
              MergeSemantics(
                child: LabeledFieldWidget(
                  label: l10n.setupPlayerNameLabel,
                  child: TextField(
                    controller: _nameController,
                    autofocus: true,
                    maxLength: 24,
                    style: tt.titleLarge,
                    decoration: InputDecoration(errorText: _error),
                    onChanged: (_) => setState(() => _error = null),
                    onSubmitted: (_) => _createPlayer(),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.space4),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: _isCreating ? null : _createPlayer,
                child: _isCreating
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.playersCreatePlayer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
