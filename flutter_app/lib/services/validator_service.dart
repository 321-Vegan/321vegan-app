import 'dart:convert';
import 'package:dio/dio.dart' as dio_pkg;
import 'package:http/http.dart' as http;
import 'package:vegan_app/l10n/l10n.dart';
import '../models/validator_product.dart';
import 'auth_service.dart';
import 'dio_client.dart';

class ValidatorService {
  static const String _offBaseUrl =
      'https://world.openfoodfacts.org/api/v0/product';

  // GET /products/search?state=CREATED&page=1&page_size=100&sort_by=created_at-asc
  static Future<({List<ValidatorProduct> items, int total})>
      getCreatedProducts() async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;

      final response = await dio.get(
        '/products/search',
        queryParameters: {
          'state': 'CREATED',
          'page': 1,
          'page_size': 100,
          'sort_by': 'created_at-asc',
        },
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300) {
        final data = response.data as Map<String, dynamic>;
        final items = (data['items'] as List<dynamic>)
            .map((e) =>
                ValidatorProduct.fromJson(e as Map<String, dynamic>))
            .toList();
        final total = data['total'] as int? ?? items.length;
        return (items: items, total: total);
      }
      return (items: <ValidatorProduct>[], total: 0);
    } catch (_) {
      return (items: <ValidatorProduct>[], total: 0);
    }
  }

  // GET /products/{id} — the product as it is now: the session list was
  // loaded at the start and may be stale (another contributor treated it).
  // Returns null on network/parse error so callers can decide to proceed.
  static Future<ValidatorProduct?> getProduct(int id) async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;

      final response = await dio.get(
        '/products/$id',
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300) {
        return ValidatorProduct.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /products/{id}/lock — take or renew the validation lock (it expires
  // after 10 minutes on the API). Returns the lock of the contributor already
  // on the product (423), or null once it's ours. The lock is a convenience:
  // any other error also returns null, never preventing the validation.
  static Future<ProductLock?> lockProduct(int id) async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;
      await dio.post(
        '/products/$id/lock',
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );
      return null;
    } on dio_pkg.DioException catch (e) {
      return _lockHolder(e);
    } catch (_) {
      return null;
    }
  }

  // DELETE /products/{id}/lock — release our lock (no-op if someone else
  // holds it). Best effort: the lock expires on its own otherwise.
  static Future<void> unlockProduct(int id) async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;
      await dio.delete(
        '/products/$id/lock',
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );
    } catch (_) {}
  }

  static ProductLock? _lockHolder(dio_pkg.DioException e) {
    final response = e.response;
    if (response?.statusCode != 423) return null;
    final data = response!.data;
    final detail = data is Map<String, dynamic> ? data['detail'] : null;
    if (detail is Map<String, dynamic>) return ProductLock.fromJson(detail);
    return ProductLock(lockedBy: l10n.checkSomeone);
  }

  // PUT /products/{id} — set state=WAITING_PUBLISH + validation fields.
  // `lockedBy` is set when another contributor holds the product's lock.
  static Future<({bool ok, ProductLock? lockedBy})> validateProduct({
    required int id,
    required String ean,
    required String state,
    required String status,
    required String productType,
    String? name,
    String? description,
    int? brandId,
    String? problemDescription,
    bool biodynamic = false,
    bool hasNonVeganOldRecipe = false,
  }) async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;

      final body = <String, dynamic>{
        'ean': ean,
        'state': state,
        'status': status,
        'product_type': productType,
        if (name != null && name.isNotEmpty) 'name': name,
        if (description != null) 'description': description,
        if (brandId != null) 'brand_id': brandId,
        // Always sent: the API only updates the fields it receives, so an
        // omitted field would keep the problem of a product now vegan.
        'problem_description':
            problemDescription != null && problemDescription.isNotEmpty
                ? problemDescription
                : null,
        'biodynamic': biodynamic,
        'has_non_vegan_old_receipe': hasNonVeganOldRecipe,
      };

      final response = await dio.put(
        '/products/$id',
        data: body,
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      final ok = response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300;
      return (ok: ok, lockedBy: null);
    } on dio_pkg.DioException catch (e) {
      return (ok: false, lockedBy: _lockHolder(e));
    } catch (_) {
      return (ok: false, lockedBy: null);
    }
  }

  // GET /brands/lookalike?name={name} — the brand whose name is close enough
  // (similarity ≥ 0.75 on the API), or null. Stricter than the first ranked
  // result, to pre-fill the brand without picking a wrong one.
  static Future<ValidatorBrand?> findBrandLookalike(String name) async {
    if (name.trim().isEmpty) return null;
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;
      final response = await dio.get(
        '/brands/lookalike',
        queryParameters: {'name': name.trim()},
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );
      if (response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300 &&
          response.data is Map<String, dynamic>) {
        return ValidatorBrand.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // POST /brands/
  static Future<ValidatorBrand?> createBrand({
    required String name,
    int? parentId,
  }) async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;
      final response = await dio.post(
        '/brands/',
        data: {
          'name': name,
          if (parentId != null) 'parent_id': parentId,
        },
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );
      if (response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300) {
        return ValidatorBrand.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // GET /brands/search/ranked?name={query}
  static Future<List<ValidatorBrand>> searchBrands(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;

      final response = await dio.get(
        '/brands/search/ranked',
        queryParameters: {'name': query.trim(), 'page_size': 10},
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300) {
        final data = response.data as Map<String, dynamic>;
        final items = (data['items'] as List<dynamic>? ?? [])
            .map((e) =>
                ValidatorBrand.fromJson(e as Map<String, dynamic>))
            .toList();
        return items;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // DELETE /products/{id}
  static Future<bool> deleteProduct(int id) async {
    try {
      final dio = await DioClient.getDio();
      final token = AuthService.accessToken;

      final response = await dio.delete(
        '/products/$id',
        options: dio_pkg.Options(
          headers: {
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );

      return response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300;
    } catch (_) {
      return false;
    }
  }

  // OpenFoodFacts product data
  static Future<OffProductData> fetchOffData(String ean) async {
    try {
      final uri = Uri.parse('$_offBaseUrl/$ean.json');
      final response = await http
          .get(uri, headers: {'User-Agent': '321Vegan - Flutter App'})
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) return const OffProductData();

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (json['status'] == 0) return const OffProductData();

      final product = json['product'] as Map<String, dynamic>? ?? {};
      final brands = product['brands'] as String?;
      final productName = product['product_name'] as String?;

      final rawAdditives =
          (product['additives_tags'] as List<dynamic>? ?? [])
              .map((a) => (a as String).replaceAll('en:', '').toUpperCase())
              .toList();

      // No brand on OFF: some names read "Product - Brand"
      final nameParts = productName?.split(' - ') ?? const <String>[];
      final brandName = (brands?.trim().isNotEmpty ?? false)
          ? brands!.split(',').first.trim()
          : nameParts.length > 1
              ? nameParts[1].trim()
              : null;

      return OffProductData(
        productName: productName,
        brandName: brandName?.isNotEmpty == true ? brandName : null,
        ingredients: product['ingredients_text'] as String?,
        imageUrl: product['image_url'] as String?,
        additives: rawAdditives,
      );
    } catch (_) {
      return const OffProductData();
    }
  }
}
