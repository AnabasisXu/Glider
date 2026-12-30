import 'package:flutter/material.dart';
import 'package:glider/common/constants/app_spacing.dart';
import 'package:glider/common/translation/translation_service.dart';
import 'package:glider/common/widgets/hacker_news_text.dart';
import 'package:glider/l10n/extensions/app_localizations_extension.dart';

class TranslateDialog extends StatefulWidget {
  const TranslateDialog(
    this.text, {
    this.service,
    super.key,
  });

  final String text;
  final TranslationService? service;

  @override
  State<TranslateDialog> createState() => _TranslateDialogState();
}

class _TranslateDialogState extends State<TranslateDialog> {
  late final TranslationService _service =
      widget.service ?? TranslationService();
  String? _translation;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _translate();
  }

  @override
  void dispose() {
    if (widget.service == null) {
      _service.close();
    }
    super.dispose();
  }

  Future<void> _translate() async {
    try {
      final translation = await _service.translate(widget.text);
      if (!mounted) return;
      setState(() => _translation = translation);
    } on Object {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _retry() async {
    setState(() {
      _translation = null;
      _failed = false;
    });
    await _translate();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(context.l10n.translation),
      contentPadding: const EdgeInsets.all(AppSpacing.m),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_translation != null)
                SelectionArea(
                  child: Text(
                    _translation!,
                    style: theme.textTheme.bodyMedium,
                  ),
                )
              else if (_failed)
                Text(context.l10n.failure)
              else
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: CircularProgressIndicator(),
                  ),
                ),
              const Divider(height: AppSpacing.xl),
              Text(
                context.l10n.original,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              SelectionArea(
                child: HackerNewsText(
                  widget.text,
                  useInAppBrowser: false,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (_failed)
          TextButton(
            onPressed: _retry,
            child: Text(context.l10n.retry),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
