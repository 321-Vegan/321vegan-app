import 'package:flutter/material.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/themes/app_colors.dart';

List<({String value, String label, Color color})> get productReviewStatuses => [
  (value: 'NOT_FOUND', label: l10n.checkUnknown, color: const Color(0xFF616161)),
  (value: 'MAYBE_VEGAN', label: l10n.checkMaybe, color: const Color.fromARGB(255, 250, 146, 90)),
  (value: 'VEGAN', label: l10n.additiveVegan, color: const Color(0xFF2E7D32)),
  (value: 'NON_VEGAN', label: l10n.checkNotVegan, color: const Color(0xFFC62828)),
];

// Same states and order as the tool (PRODUCT_STATES): "Publié" for admins
// only, "Cosmétique à vérif" last, apart from the brand contact flow.
List<({String value, String label, Color color, bool adminOnly})> get productStates => [
  (value: 'CREATED', label: l10n.stateCreated, color: const Color(0xFF757575), adminOnly: false),
  (value: 'NEED_CONTACT', label: l10n.stateNeedContact, color: const Color(0xFFF57C00), adminOnly: false),
  (value: 'WAITING_BRAND_REPLY', label: l10n.stateContacted, color: kAccessibilityBlue, adminOnly: false),
  (value: 'WAITING_PUBLISH', label: l10n.stateToPublish, color: const Color(0xFF4527A0), adminOnly: false),
  (value: 'PUBLISHED', label: l10n.statePublished, color: kSemanticSuccess, adminOnly: true),
  (value: 'TO_INVESTIGATE', label: l10n.stateInvestigate, color: const Color(0xFF00838F), adminOnly: false),
];

// States that aren't a real "is it vegan" verdict: the status is then
// locked to "Maybe vegan".
const maybeVeganOnlyStates = {'NEED_CONTACT', 'TO_INVESTIGATE'};

// Product type — food / cosmetic / household cleaner.
List<({String value, String label, Color color})> get productTypes => [
  (value: 'FOOD', label: l10n.typeFood, color: const Color(0xFF616161)),
  (value: 'COSMETIC', label: l10n.searchCosmetic, color: const Color(0xFF616161)),
  (value: 'HOUSEHOLD', label: l10n.typeHousehold, color: const Color(0xFF616161)),
];

// Use for highlight in validating products
const nonVeganIngredientKeywords = [
  // Multi-word first (matched before shorter forms by regex length sort)
  "cire d'abeille", "beeswax",
  "graisse animale", "animal fat",
  "lécithine animale", "lecithine animale", "animal lecithin",
  "gélatine de", "gelatine de",
  // Single animal products
  "gélatine", "gelatine",
  "lactosérum", "lactoserum",
  "caséine", "caseine",
  "collagène", "collagene", "collagen",
  "présure", "presure", "rennet",
  "crustacés", "crustaces", "crustaceans",
  "mollusques", "mollusc",
  "cochenille",
  "propolis",
  "anchovies", "anchovy", "anchois",
  "emmental", "fromage", "cheese",
  "beurre", "butter",
  "lactose",
  "lait", "milk",
  "oeuf", "œuf", "egg",
  "poisson", "fish",
  "viande", "meat",
  "boeuf", "beef",
  "poulet", "chicken",
  "bacon",
  "porc", "pork",
  "veau",
  "miel", "honey",
  "crème", "creme", "cream",
  "bonite",
  "collagène", "collagen"
];

const maybeVeganIngredientKeywords = [
  "arômes naturels", "aromes naturels", "natural flavour",
  "arôme naturel", "arome naturel",
  "arômes", "aromes", "arôme", "arome", "flavour",
  "vitamine d", "vitamin d",
  "taurine",
];

// E-numbers definitely non-vegan
const nonVeganENumbers = {
  "E120", "E441", "E542", "E901", "E904", "E910", "E913",
  "E920", "E921", "E966", "E1105",
};

// E-numbers sometimes non-vegan depending on origin
const maybeVeganENumbers = {
  "E170", "E252", "E270", "E322", "E325", "E326", "E327",
  "E422", "E430", "E431", "E432", "E433", "E434", "E435", "E436",
  "E442", "E470A", "E470B",
  "E472A", "E472B", "E472C", "E472D", "E472E", "E472F",
  "E473", "E474", "E475", "E476", "E477", "E478", "E479B",
  "E481", "E482", "E483", "E491", "E492", "E493", "E494", "E495",
  "E570", "E572", "E585", "E627", "E628", "E631", "E633", "E635", "E640",
  "E161G", "E161H", "E161I", "E161J",
};

Color statusColor(String status) =>
    productReviewStatuses.firstWhere((s) => s.value == status,
        orElse: () => (value: '', label: '', color: Colors.grey)).color;

String statusLabel(String status) =>
    productReviewStatuses.firstWhere((s) => s.value == status,
        orElse: () => (value: '', label: status, color: Colors.grey)).label;
