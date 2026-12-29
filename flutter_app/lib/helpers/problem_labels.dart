import 'package:vegan_app/helpers/slug.dart';

/// The reasons why a product isn't vegan, typed in French by the reviewers
/// ("Lait, Œuf"), in English. Keys as [foldAccents] gives them.
const Map<String, String> _english = {
  // Animal products
  'lait': 'milk',
  'lait en poudre': 'milk powder',
  'poudre de lait': 'milk powder',
  'lait ecreme en poudre': 'skimmed milk powder',
  "lait d'anesse": "donkey's milk",
  'proteine de lait': 'milk protein',
  'proteines de lait': 'milk proteins',
  'substrat laitier': 'milk-based substrate',
  'lactose': 'lactose',
  'lactoserum': 'whey',
  'lactoserum en poudre': 'whey powder',
  'beurre': 'butter',
  'babeurre': 'buttermilk',
  'babeurre en poudre': 'buttermilk powder',
  'creme': 'cream',
  'fromage': 'cheese',
  'fromage en poudre': 'cheese powder',
  'presure': 'rennet',
  'presure animale': 'animal rennet',
  'oeuf': 'egg',
  'oeufs': 'eggs',
  "blanc d'oeuf": 'egg white',
  "poudre d'oeuf": 'egg powder',
  'miel': 'honey',
  'propolis': 'propolis',
  'gelee royale': 'royal jelly',
  "cire d'abeille": 'beeswax',
  'gelatine': 'gelatine',
  'gelatine de porc': 'pork gelatine',
  'gelatine de boeuf': 'beef gelatine',
  'collagene': 'collagen',
  'collagene bovin': 'bovine collagen',
  'keratine': 'keratin',
  'lanoline': 'lanolin',
  'soie': 'silk',
  'shellac': 'shellac',
  'gomme laque': 'shellac',
  'carmin': 'carmine',
  'carmins': 'carmine',
  'acide carminique': 'carminic acid',
  'cochenille': 'cochineal',
  'cochenilles': 'cochineal',
  'viande': 'meat',
  'viande de poulet': 'chicken meat',
  'viande de boeuf': 'beef',
  'viande de boeuf en poudre': 'beef powder',
  'extrait de boeuf': 'beef extract',
  'boeuf': 'beef',
  'poulet': 'chicken',
  'poudre de poulet': 'chicken powder',
  'graisse animale': 'animal fat',
  'graisse de poulet': 'chicken fat',
  'graisse de canard': 'duck fat',
  "graisse d'oie": 'goose fat',
  'saindoux': 'lard',
  'sodium tallowate': 'sodium tallowate',
  'glycerol animal': 'animal glycerol',
  'poisson': 'fish',
  'poissons': 'fish',
  'anchois': 'anchovies',
  'thon': 'tuna',
  'saumon': 'salmon',
  'bonite': 'bonito',
  'crevette': 'prawn',
  'crevettes': 'prawns',
  'poudre de crevette': 'prawn powder',
  'crustaces': 'crustaceans',
  'mollusques': 'molluscs',
  'huitre': 'oyster',
  'huitres': 'oysters',
  'moule': 'mussel',
  'encre de seiche': 'cuttlefish ink',
  'parmesan': 'parmesan',
  'emmental': 'emmental',
  'mozzarella': 'mozzarella',
  // Flavourings, vitamins, processes
  'aromes': 'flavourings',
  'aromes naturels': 'natural flavourings',
  "aromes d'origine animale": 'flavourings of animal origin',
  "aromes naturels d'origine animale": 'natural flavourings of animal origin',
  'aromes contenant du poulet': 'flavourings containing chicken',
  'aromes non vegan': 'non-vegan flavourings',
  'additifs': 'additives',
  'exhausteurs de gout': 'flavour enhancers',
  'ingredients inconnus': 'unknown ingredients',
  'parfum': 'fragrance',
  'vitamines': 'vitamins',
  'vitamine d': 'vitamin D',
  'vitamine d animale': 'animal vitamin D',
  "vitamine d d'origine animale": 'vitamin D of animal origin',
  'laine de mouton': "sheep's wool",
  'laine de moutons': "sheep's wool",
  'ferments pas vegan': 'non-vegan cultures',
  'clarification du vin': 'wine fining',
  'filtration avec de la gelatine': 'filtered with gelatine',
  'gelatine dans la filtration du jus': 'gelatine used to filter the juice',
  'filtration jus de pomme avec de la gelatine':
      'apple juice filtered with gelatine',
  'jus de pomme filtre avec de la gelatine':
      'apple juice filtered with gelatine',
  'utilisation de gelatine': 'use of gelatine',
  'utilisation de gelatine de porc lors de la filtration.':
      'filtered with pork gelatine',
  'clarification avec gelatine': 'clarified with gelatine',
  'clarification avec de la gelatine': 'clarified with gelatine',
  "clarification avec de la gelatine d'origine animale":
      'clarified with gelatine of animal origin',
  "clarifie avec des produits d'origine animale":
      'clarified with products of animal origin',
  "clarification avec des produits d'origine animale":
      'clarified with products of animal origin',
  'methode de clarification avec des produits animaux':
      'clarified with animal products',
  'utilisation de singes pour la recolte': 'monkeys used for harvesting',
  'utilisation de singes pour la recolte des noix de coco':
      'monkeys used to harvest the coconuts',
  'utilisation de chiens pour la recolte des truffes':
      'dogs used to harvest the truffles',
  "exploitation d'animaux pour la recolte des truffes":
      'animals exploited to harvest the truffles',
  'exploitation animale pour la recolte des truffes':
      'animals exploited to harvest the truffles',
  // Brands
  'pas cruelty free': 'not cruelty-free',
  'pas cruelty-free': 'not cruelty-free',
  'pas cf': 'not cruelty-free',
  'non cf': 'not cruelty-free',
  'marque non cruelty free': 'brand not cruelty-free',
  'marque non cruelty-free': 'brand not cruelty-free',
  'marque non crueltyfree': 'brand not cruelty-free',
  'marque pas cruelty free': 'brand not cruelty-free',
  'marque non cf': 'brand not cruelty-free',
  'marque cruelty free ?': 'is the brand cruelty-free?',
  'pas cruelty free a priori': 'probably not cruelty-free',
  'vente en chine': 'sold in China',
  'test sur animaux': 'animal testing',
  'tests sur animaux': 'animal testing',
  'formule vegan ?': 'is the formula vegan?',
  'pas de logo vegan': 'no vegan label',
  'pas vegan selon la faq sur leur site':
      'not vegan according to the FAQ on their website',
  'la marque ne peut pas garantir que le produit est vegan':
      "the brand can't guarantee that the product is vegan",
  "la marque ne veut pas confirmer que les additifs ne sont pas d'origine "
          'animale':
      "the brand won't confirm that the additives aren't of animal origin",
  'reponse de la marque': "brand's reply",
};

final _separator = RegExp(r'\s*[,;+/]\s*|\s+et\s+');
final _additive = RegExp(r'^e\d+[a-z]*$');
final _inBrackets = RegExp(r'^(.+?)\s*\((.+)\)$');

/// [problem] as shown: as typed in French, or in English when every part of
/// it is known ("Lait, Œuf" → "Milk, Egg"). Otherwise all of it stays in
/// French: half of each would be harder to understand.
String problemLabel(String problem, {required bool english}) {
  if (!english) return problem;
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
  final english = _english[folded];
  if (english == null) return null;
  final first = part.trim()[0];
  return first == first.toUpperCase()
      ? '${english[0].toUpperCase()}${english.substring(1)}'
      : english;
}
