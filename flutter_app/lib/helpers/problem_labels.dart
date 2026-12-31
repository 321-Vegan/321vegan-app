import 'package:vegan_app/helpers/slug.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/services/language_service.dart';

/// The reasons why a product isn't vegan, typed in French by the reviewers
/// ("Lait, Œuf"), are recognised by their French text in lib/assets/content
/// (`reason.<key>`). Here, the other ways they are typed, as [foldAccents]
/// gives them, with the key they stand for.
const Map<String, String> _otherSpellings = {
  'poudre de lait': 'lait_en_poudre',
  'gomme laque': 'shellac',
  'carmins': 'carmin',
  'cochenilles': 'cochenille',
  'boeuf': 'viande_de_boeuf',
  'poissons': 'poisson',
  'laine de moutons': 'laine_de_mouton',
  'jus de pomme filtre avec de la gelatine':
      'filtration_jus_de_pomme_avec_de_la_gelatine',
  'clarification avec de la gelatine': 'clarification_avec_gelatine',
  "clarification avec des produits d'origine animale":
      'clarifie_avec_des_produits_d_origine_animale',
  'exploitation animale pour la recolte des truffes':
      'exploitation_d_animaux_pour_la_recolte_des_truffes',
  'pas cruelty-free': 'pas_cruelty_free',
  'pas cf': 'pas_cruelty_free',
  'non cf': 'pas_cruelty_free',
  'marque non cruelty-free': 'marque_non_cruelty_free',
  'marque non crueltyfree': 'marque_non_cruelty_free',
  'marque pas cruelty free': 'marque_non_cruelty_free',
  'marque non cf': 'marque_non_cruelty_free',
  'tests sur animaux': 'test_sur_animaux',
};

const _prefix = 'reason.';

/// The key of each French reason, as [foldAccents] gives it.
Map<String, String> _keys = const {};

String? _keyOf(String folded) {
  // Filled on the first use: the texts are loaded at startup
  if (_keys.isEmpty) {
    _keys = {
      for (final reason in ContentTexts.frenchOf(_prefix))
        foldAccents(reason.value): reason.key,
    };
  }
  final other = _otherSpellings[folded];
  return other == null ? _keys[folded] : '$_prefix$other';
}

final _separator = RegExp(r'\s*[,;+/]\s*|\s+et\s+');
final _additive = RegExp(r'^e\d+[a-z]*$');
final _inBrackets = RegExp(r'^(.+?)\s*\((.+)\)$');

/// [problem] as shown: as typed in French, or in the app's language when
/// every part of it is known ("Lait, Œuf" → "Milk, Egg"). Otherwise all of it
/// stays in French: half of each would be harder to understand.
String problemLabel(String problem) {
  if (LanguageService.isFrench) return problem;
  final whole = _translate(problem.trim());
  if (whole != null) return whole;
  final parts = problem
      .split(_separator)
      .where((part) => part.trim().isNotEmpty)
      .map(_translate)
      .toList();
  return parts.isEmpty || parts.contains(null) ? problem : parts.join(', ');
}

/// One reason, keeping its capital: "Carmin (E120)" → "Carmine (E120)".
String? _translate(String part) {
  final folded = foldAccents(part.trim()).replaceAll('’', "'");
  if (_additive.hasMatch(folded)) {
    return 'E${folded.substring(1)}';
  }
  final brackets = _inBrackets.firstMatch(part.trim());
  if (brackets != null) {
    final outside = _translate(brackets[1]!);
    final inside = _translate(brackets[2]!);
    return outside == null || inside == null ? null : '$outside ($inside)';
  }
  final key = _keyOf(folded);
  final label = key == null ? null : ContentTexts.find(key);
  if (label == null) return null;
  final first = part.trim()[0];
  return first == first.toUpperCase()
      ? '${label[0].toUpperCase()}${label.substring(1)}'
      : label;
}
