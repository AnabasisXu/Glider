import 'package:flutter/widgets.dart';
import 'package:glider/l10n/extensions/app_localizations_extension.dart';
import 'package:glider_domain/glider_domain.dart';

extension TranslationTierExtension on TranslationTier {
  String label(BuildContext context) => switch (this) {
        TranslationTier.fast => context.l10n.translationTierFast,
        TranslationTier.balanced => context.l10n.translationTierBalanced,
        TranslationTier.best => context.l10n.translationTierBest,
      };
}

extension TranslationProviderExtension on TranslationProvider {
  String label(BuildContext context) => switch (this) {
        TranslationProvider.bilibili =>
          context.l10n.translationProviderBilibili,
        TranslationProvider.custom => context.l10n.translationProviderCustom,
      };
}
