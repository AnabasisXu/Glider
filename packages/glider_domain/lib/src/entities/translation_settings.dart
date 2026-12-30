enum TranslationTier {
  fast(model: 'Index-Translate-2B', maxItems: 12, maxCharacters: 1500),
  balanced(model: 'Index-Translate-9B', maxItems: 8, maxCharacters: 1200),
  best(model: 'Index-Translate-35B-A3B', maxItems: 4, maxCharacters: 800);

  const TranslationTier({
    required this.model,
    required this.maxItems,
    required this.maxCharacters,
  });

  final String model;
  final int maxItems;
  final int maxCharacters;
}

enum TranslationProvider { bilibili, custom }
