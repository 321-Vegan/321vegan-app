class ENumberItem {
  /// In French, like [description]. In the app's language: [displayName],
  /// [displayDescription].
  final String name;
  final String? nameEn;
  final List<String> alternativeNames;
  final String eNumber;
  final String state;
  final String description;
  final String? descriptionEn;
  final List<Source> sources;
  final List<String> veganAlternatives;

  ENumberItem({
    required this.name,
    required this.alternativeNames,
    required this.eNumber,
    required this.state,
    required this.description,
    required this.sources,
    required this.veganAlternatives,
    this.nameEn,
    this.descriptionEn,
  });

  String displayName({required bool english}) =>
      english ? nameEn ?? name : name;

  /// Empty in English when it isn't translated.
  String displayDescription({required bool english}) =>
      english ? descriptionEn ?? '' : description;

  /// Whether [query] (lowercase) is in the name. In English, also in the
  /// French one: it's what is written on the packagings.
  bool matchesName(String query, {required bool english}) =>
      name.toLowerCase().contains(query) ||
      (english && (nameEn ?? '').toLowerCase().contains(query));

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
      name: json['name_fr'],
      nameEn: json['name'],
      alternativeNames: altNamesFromJson,
      eNumber: json['e_number'],
      state: json['state'],
      description: json['description_fr'] ?? '',
      descriptionEn: json['description_en'],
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
