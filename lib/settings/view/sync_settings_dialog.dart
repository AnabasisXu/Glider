import 'package:flutter/material.dart';
import 'package:glider/common/constants/app_spacing.dart';
import 'package:glider/favorites/cubit/favorites_cubit.dart';
import 'package:glider/l10n/extensions/app_localizations_extension.dart';
import 'package:glider/sync/models/sync_config.dart';
import 'package:go_router/go_router.dart';

/// Edits the upload target: one endpoint URL and its bearer token.
class SyncSettingsDialog extends StatefulWidget {
  const SyncSettingsDialog(this._favoritesCubit, {super.key});

  final FavoritesCubit _favoritesCubit;

  @override
  State<SyncSettingsDialog> createState() => _SyncSettingsDialogState();
}

class _SyncSettingsDialogState extends State<SyncSettingsDialog> {
  late final TextEditingController _endpointController;
  late final TextEditingController _tokenController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _endpointController = TextEditingController(
      text: widget._favoritesCubit.state.syncEndpoint,
    );
    _tokenController = TextEditingController();
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final config = SyncConfig.tryParse(
      endpoint: _endpointController.text,
      token: _tokenController.text,
    );
    if (config == null) {
      setState(() => _error = context.l10n.serverSyncInvalid);
      return;
    }

    await widget._favoritesCubit.configureSync(config);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isConfigured = widget._favoritesCubit.state.syncEndpoint != null;

    return AlertDialog(
      title: Text(context.l10n.serverSync),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.serverSyncDialogDescription),
            const SizedBox(height: AppSpacing.l),
            TextField(
              controller: _endpointController,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: context.l10n.serverSyncEndpoint,
                hintText: context.l10n.serverSyncEndpointHint,
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            TextField(
              controller: _tokenController,
              autocorrect: false,
              obscureText: true,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: context.l10n.serverSyncToken,
                helperText: context.l10n.serverSyncTokenHelper,
              ),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: AppSpacing.m),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (isConfigured)
          TextButton(
            onPressed: () async {
              await widget._favoritesCubit.disableSync();
              if (context.mounted) context.pop();
            },
            child: Text(context.l10n.serverSyncDisable),
          ),
        TextButton(
          onPressed: () => context.pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
