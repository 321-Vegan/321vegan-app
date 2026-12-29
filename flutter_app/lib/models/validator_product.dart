import 'package:vegan_app/l10n/l10n.dart';

class ValidatorBrand {
  final int id;
  final String name;

  /// The brand's general answer, or else the one it inherits from its
  /// closest parent brand having one.
  final String? background;

  /// The name of the parent brand [background] is inherited from, null when
  /// it is the brand's own.
  final String? backgroundParentName;

  ValidatorBrand({
    required this.id,
    required this.name,
    this.background,
    this.backgroundParentName,
  });

  factory ValidatorBrand.fromJson(Map<String, dynamic> json) {
    final source = json['root_background_brand'] as Map<String, dynamic>?;
    final id = json['id'] as int;
    return ValidatorBrand(
      id: id,
      name: json['name'] as String,
      // root_background: not sent by an API older than the inheritance
      background: (json['root_background'] ?? json['background']) as String?,
      backgroundParentName: source != null && source['id'] != id
          ? source['name'] as String?
          : null,
    );
  }
}

class ValidatorProduct {
  final int id;
  final String ean;
  final String? name;
  final String? description;
  final String? problemDescription;
  final String status;
  final String state;
  final String productType;
  final DateTime? createdAt;
  final String? image;
  final String? brandAnswer;
  final ValidatorBrand? brand;
  final bool biodynamic;
  final bool? hasNonVeganOldReceipe;

  ValidatorProduct({
    required this.id,
    required this.ean,
    this.name,
    this.description,
    this.problemDescription,
    required this.status,
    required this.state,
    this.productType = 'FOOD',
    this.createdAt,
    this.image,
    this.brandAnswer,
    this.brand,
    this.biodynamic = false,
    this.hasNonVeganOldReceipe,
  });

  factory ValidatorProduct.fromJson(Map<String, dynamic> json) {
    return ValidatorProduct(
      id: json['id'] as int,
      ean: json['ean'] as String,
      name: json['name'] as String?,
      description: json['description'] as String?,
      problemDescription: json['problem_description'] as String?,
      status: json['status'] as String? ?? 'VEGAN',
      state: json['state'] as String? ?? 'CREATED',
      productType: json['product_type'] as String? ?? 'FOOD',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      image: json['image'] as String?,
      brandAnswer: json['brand_answer'] as String?,
      brand: json['brand'] != null
          ? ValidatorBrand.fromJson(json['brand'] as Map<String, dynamic>)
          : null,
      biodynamic: json['biodynamic'] as bool? ?? false,
      hasNonVeganOldReceipe: json['has_non_vegan_old_receipe'] as bool?,
    );
  }
}

/// The validation lock of a product held by another contributor (API answers
/// 423 with it), so that two people don't verify the same product.
class ProductLock {
  final String lockedBy;
  final DateTime? lockedAt;

  const ProductLock({required this.lockedBy, this.lockedAt});

  factory ProductLock.fromJson(Map<String, dynamic> json) {
    return ProductLock(
      lockedBy: json['locked_by'] as String? ?? l10n.checkSomeone,
      lockedAt: json['locked_at'] != null
          ? DateTime.tryParse(json['locked_at'] as String)
          : null,
    );
  }
}

class OffProductData {
  final String? productName;
  final String? brandName;
  final String? ingredients;
  final String? imageUrl;
  final List<String> additives;

  const OffProductData({
    this.productName,
    this.brandName,
    this.ingredients,
    this.imageUrl,
    this.additives = const [],
  });
}
