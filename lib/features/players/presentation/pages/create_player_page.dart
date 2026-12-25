import 'package:flutter/material.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../providers/players_provider.dart';
import '../state/player_form_state.dart';
import '../widgets/player_form_field_widget.dart';
import '../widgets/player_form_layout_widget.dart';

class CreatePlayerPage extends ConsumerStatefulWidget {
  const CreatePlayerPage({super.key});

  @override
  ConsumerState<CreatePlayerPage> createState() => _CreatePlayerPageState();
}

class _CreatePlayerPageState extends ConsumerState<CreatePlayerPage> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    // Do NOT touch `ref` here: `ref.invalidate` reaches through the
    // already-disposing ConsumerStatefulElement and throws while the
    // widget tree is finalized (Sentry MY-DARTS-9). `createPlayerProvider`
    // is autoDispose, so it resets to PlayerFormState.initial() on its own
    // once this page unmounts.
    super.dispose();
  }

  void _submit() {
    ref.read(createPlayerProvider.notifier).submit();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PlayerFormState>(createPlayerProvider, (prev, next) {
      final wasSubmitting = prev?.isSubmitting ?? false;
      if (wasSubmitting && !next.isSubmitting && next.nameError == null) {
        // Not a plain pop: Back may already have closed the page while the
        // write was running.
        popOrGo(context, GameRoutes.players);
      }
    });

    final state = ref.watch(createPlayerProvider);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.players),
        ),
        title: Text(l10n.playersNewPlayer),
      ),
      body: PlayerFormLayoutWidget(
        submitLabel: l10n.playersCreatePlayer,
        onSubmit: state.isSubmitting ? null : _submit,
        children: [
          PlayerFormFieldWidget(
            controller: _controller,
            focusNode: _focusNode,
            error: state.nameError,
            onChanged: (v) =>
                ref.read(createPlayerProvider.notifier).setName(v),
            onSubmitted: _submit,
          ),
        ],
      ),
    );
  }
}
