import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:glider/common/constants/app_spacing.dart';
import 'package:glider/common/translation/translation_service.dart';
import 'package:glider/common/widgets/hacker_news_text.dart';
import 'package:glider/item_tree/cubit/item_tree_cubit.dart';
import 'package:glider/l10n/extensions/app_localizations_extension.dart';
import 'package:glider/settings/cubit/settings_cubit.dart';
import 'package:glider_domain/glider_domain.dart';

class TranslateCommentsPage extends StatefulWidget {
  const TranslateCommentsPage(
    this._itemRepository,
    this._itemTreeCubit,
    this._settingsCubit, {
    required this.id,
    super.key,
  });

  final ItemRepository _itemRepository;
  final ItemTreeCubit _itemTreeCubit;
  final SettingsCubit _settingsCubit;
  final int id;

  @override
  State<TranslateCommentsPage> createState() => _TranslateCommentsPageState();
}

class _CommentEntry {
  _CommentEntry({
    required this.id,
    required this.author,
    required this.text,
  });

  final int id;
  final String author;
  final String text;
  String? translation;
  bool failed = false;
}

class _TranslateCommentsPageState extends State<TranslateCommentsPage> {
  static const _limit = 30;
  static const _fetchConcurrency = 5;

  final List<_CommentEntry> _entries = [];
  TranslationService? _service;
  bool _loading = true;
  bool _translating = false;
  bool _showOriginal = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _service?.close();
    super.dispose();
  }

  Future<void> _start() async {
    final settings = widget._settingsCubit.state;
    final apiKey = await widget._settingsCubit.getCustomTranslationApiKey();
    final service = TranslationService(
      tier: settings.translationTier,
      provider: settings.translationProvider,
      customUrl: settings.customTranslationUrl,
      customModel: settings.customTranslationModel,
      customApiKey: apiKey,
    );
    _service = service;

    final ids = <int>[
      for (final descendant
          in widget._itemTreeCubit.state.data ?? <ItemDescendant>[])
        if (descendant.depth > 0) descendant.id,
    ];

    var cursor = 0;
    while (_entries.length < _limit && cursor < ids.length) {
      final batch = ids.skip(cursor).take(_fetchConcurrency).toList();
      cursor += batch.length;
      final fetched = await Future.wait(
        batch.map((id) async {
          try {
            return await widget._itemRepository.getItem(id);
          } on Object {
            return null;
          }
        }),
      );
      for (final item in fetched) {
        final text = item?.text?.trim() ?? '';
        if (item == null || text.isEmpty) continue;
        _entries.add(
          _CommentEntry(
            id: item.id,
            author: item.username ?? '',
            text: text,
          ),
        );
        if (_entries.length >= _limit) break;
      }
      if (mounted) setState(() {});
    }

    if (_entries.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    if (mounted) setState(() => _loading = false);
    await _translate();
  }

  Future<void> _translate() async {
    if (_translating) return;

    final pending = <String, Queue<int>>{};
    final texts = <String>[];
    for (var i = 0; i < _entries.length; i++) {
      if (_entries[i].translation != null) continue;
      pending.putIfAbsent(_entries[i].text, Queue<int>.new).add(i);
      texts.add(_entries[i].text);
    }
    if (texts.isEmpty) return;

    setState(() => _translating = true);
    final service = _service;
    if (service == null) return;
    await for (final chunk in service.translateChunks(texts)) {
      if (!mounted) return;
      setState(() {
        for (var j = 0; j < chunk.originals.length; j++) {
          final index = pending[chunk.originals[j]]?.removeFirst();
          if (index == null) continue;
          if (chunk.failed) {
            _entries[index].failed = true;
          } else {
            _entries[index].translation = chunk.translations[j];
            _entries[index].failed = false;
          }
        }
      });
    }
    if (mounted) setState(() => _translating = false);
  }

  Future<void> _retryFailed() async {
    for (final entry in _entries) {
      if (entry.failed) entry.failed = false;
    }
    setState(() {});
    await _translate();
  }

  @override
  Widget build(BuildContext context) {
    final failed = _entries.any((entry) => entry.failed);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.translateComments),
        actions: [
          IconButton(
            icon: Icon(_showOriginal ? Icons.translate : Icons.notes),
            tooltip: _showOriginal
                ? context.l10n.showTranslation
                : context.l10n.showOriginal,
            onPressed: () => setState(() => _showOriginal = !_showOriginal),
          ),
          if (failed)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: context.l10n.retry,
              onPressed: _retryFailed,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.m),
              itemCount: _entries.length + (_translating ? 1 : 0),
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                if (index >= _entries.length) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.m),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: AppSpacing.m,
                          height: AppSpacing.m,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: AppSpacing.s),
                        Text(context.l10n.translating),
                      ],
                    ),
                  );
                }

                final entry = _entries[index];
                final translation = entry.translation;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.author,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    SelectionArea(
                      child: HackerNewsText(
                        _showOriginal ? entry.text : translation ?? entry.text,
                        useInAppBrowser: false,
                      ),
                    ),
                    if (entry.failed)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s),
                        child: Text(
                          context.l10n.failure,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}
