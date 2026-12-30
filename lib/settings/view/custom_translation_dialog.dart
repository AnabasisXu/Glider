import 'package:flutter/material.dart';
import 'package:glider/common/constants/app_spacing.dart';
import 'package:glider/common/translation/translation_service.dart';
import 'package:glider/l10n/extensions/app_localizations_extension.dart';
import 'package:glider/settings/cubit/settings_cubit.dart';
import 'package:glider_domain/glider_domain.dart';

class CustomTranslationDialog extends StatefulWidget {
  const CustomTranslationDialog(this._settingsCubit, {super.key});

  final SettingsCubit _settingsCubit;

  @override
  State<CustomTranslationDialog> createState() =>
      _CustomTranslationDialogState();
}

class _CustomTranslationDialogState extends State<CustomTranslationDialog> {
  late final TextEditingController _urlController;
  late final TextEditingController _modelController;
  late final TextEditingController _apiKeyController;
  String? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final state = widget._settingsCubit.state;
    _urlController = TextEditingController(text: state.customTranslationUrl);
    _modelController = TextEditingController(
      text: state.customTranslationModel,
    );
    _apiKeyController = TextEditingController();
    widget._settingsCubit.getCustomTranslationApiKey().then((apiKey) {
      if (mounted && apiKey != null) {
        _apiKeyController.text = apiKey;
      }
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget._settingsCubit.setCustomTranslationUrl(_urlController.text);
    await widget._settingsCubit.setCustomTranslationModel(
      _modelController.text,
    );
    await widget._settingsCubit.setCustomTranslationApiKey(
      _apiKeyController.text,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _status = null;
    });

    final service = TranslationService(
      provider: TranslationProvider.custom,
      customUrl: _urlController.text,
      customModel: _modelController.text,
      customApiKey: _apiKeyController.text,
    );
    try {
      await service.translate('Hello');
      if (mounted) setState(() => _status = context.l10n.connectionWorks);
    } on Object {
      if (mounted) setState(() => _status = context.l10n.connectionFailed);
    } finally {
      service.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.customTranslationApi),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.l10n.customTranslationEndpoint,
                hintText: 'https://api.example.com/v1/chat/completions',
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            TextField(
              controller: _modelController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.l10n.customTranslationModel,
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.l10n.customTranslationApiKey,
              ),
            ),
            if (_status case final status?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.m),
                child: Text(status),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : _test,
          child: Text(context.l10n.testConnection),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
