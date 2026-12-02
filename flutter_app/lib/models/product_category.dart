class ProductCategory {
  final int id;
  final String name;

  /// Path of the image on the API, empty when the category has none (the API
  /// sends null, e.g. once its image is deleted in the admin tool).
  final String image;

  /// Category it is a sub-category of, null for a top-level one.
  final int? parentId;

  ProductCategory({
    required this.id,
    required this.name,
    this.image = '',
    this.parentId,
  });

  factory ProductCategory.fromJson(Map<String, dynamic> json) {
    return ProductCategory(
      id: json['id'] as int,
      name: json['name'] as String,
      image: json['image'] as String? ?? '',
      parentId: json['parent_category_id'] as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductCategory &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
