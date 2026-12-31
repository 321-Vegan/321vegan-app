import 'package:vegan_app/l10n/content_texts.dart';

/// An additive. Its name and description are `additive.<code>.name` and
/// `.description` in lib/assets/content.
class ENumberItem {
  final List<String> alternativeNames;
  final String eNumber;
  final String state;
  final List<Source> sources;
  final List<String> veganAlternatives;

  ENumberItem({
    required this.alternativeNames,
    required this.eNumber,
    required this.state,
    required this.sources,
    required this.veganAlternatives,
  });

  /// In the app's language, like [description].
  String get name => ContentTexts.find('additive.$eNumber.name') ?? eNumber;

  /// Empty for most of them.
  String get description =>
      ContentTexts.find('additive.$eNumber.description') ?? '';

  /// Whether [query] (lowercase) is in the name, or in the French one: it's
  /// what is written on the packagings.
  bool matchesName(String query) => [
        name,
        ContentTexts.inFrench('additive.$eNumber.name') ?? '',
      ].any((name) => name.toLowerCase().contains(query));

  static List<ENumberItem> fromJsonList(Map<String, dynamic> json) {
    var itemList = json['items'] as List;
    return itemList.map((itemJson) => ENumberItem.fromJson(itemJson)).toList();
  }

  factory ENumberItem.fromJson(Map<String, dynamic> json) {
    var altNamesFromJson = json['alternative_names'].cast<String>();
    var sourcesFromJson = json['sources']
        .map<Source>((item) => Source.fromJson(item))
        .toList()
        .cast<Source>();

    return ENumberItem(
      alternativeNames: altNamesFromJson,
      eNumber: json['e_number'],
      state: json['state'],
      sources: sourcesFromJson,
      veganAlternatives: json['vegan_alternatives'].cast<String>(),
    );
  }
}

class Source {
  final String type;
  final String value;

  Source({required this.type, required this.value});

  factory Source.fromJson(Map<String, dynamic> json) {
    return Source(
      type: json['type'],
      value: json['value'],
    );
  }
}
