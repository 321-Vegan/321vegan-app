import 'package:vegan_app/helpers/slug.dart';

// Problem chips of the validation form, same lists as the tool's ProblemBox
// (321vegan-tool, src/features/products/ProblemBox.jsx).
const foodProblems = [
  'lait',
  'œuf',
  'miel',
  'viande',
  'poisson',
  'gélatine',
  'arômes',
  'arômes naturels',
  'vitamines',
  "cire d'abeille",
  'ingrédients inconnus',
];

const cosmeticProblems = [
  'marque non cruelty free',
  'lait',
  'œuf',
  'miel',
  'parfum',
  "cire d'abeille",
  'ingrédients inconnus',
  'formule vegan ?',
  'marque cruelty free ?',
];

/// The chips for a product type: household products use the food list.
List<String> problemsFor(String productType) =>
    productType == 'COSMETIC' ? cosmeticProblems : foodProblems;

/// "Lait ; Œuf, miel" → ["Lait", "Œuf", "miel"]
List<String> splitProblems(String text) => text
    .split(RegExp(r'[,;]+'))
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .toList();

/// Whether [problem] is in the text, typed with or without accents. The chips
/// read the text, so they stay in sync with what's typed by hand.
bool hasProblem(String text, String problem) {
  final key = foldAccents(problem);
  return splitProblems(text).any((p) => foldAccents(p) == key);
}

/// Adds [problem] (capitalized) to the text, or removes it if it's there.
String toggleProblem(String text, String problem) {
  final key = foldAccents(problem);
  final problems = splitProblems(text);
  if (problems.any((p) => foldAccents(p) == key)) {
    problems.removeWhere((p) => foldAccents(p) == key);
  } else {
    problems.add(problem[0].toUpperCase() + problem.substring(1));
  }
  return problems.join(', ');
}
