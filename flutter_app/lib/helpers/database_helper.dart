import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:archive/archive.dart';
import 'package:vegan_app/models/brand_tree.dart';

class DatabaseHelper {
  // A future, so concurrent first calls share one copy of the asset.
  static Future<Database>? _database;
  static Database? _cosmeticsDatabase;
  static Future<BrandTree>? _brandTree;

  static final DatabaseHelper instance = DatabaseHelper._init();

  DatabaseHelper._init();

  Future<Database> get cosmeticsDatabase async {
    if (_cosmeticsDatabase != null) return _cosmeticsDatabase!;
    _cosmeticsDatabase =
        await _initDB('cosmetics.db', 'lib/assets/cosmetics.db.gz');
    return _cosmeticsDatabase!;
  }

  Future<Database> get database => _database ??= _initProductsDB();

  Future<Database> _initProductsDB() async {
    final db =
        await _initDB('vegan_products.db', 'lib/assets/vegan_products.db.gz');
    // Exports made before the product type (the sample database, a build
    // from an older export) get an empty column: those products count as
    // food until the API refresh fills it in.
    final columns = await db.rawQuery('PRAGMA table_info(products)');
    if (!columns.any((column) => column['name'] == 'product_type')) {
      await db.execute('ALTER TABLE products ADD COLUMN product_type TEXT');
    }
    return db;
  }

  Future<Database> _initDB(String dbFileName, String assetPath) async {
    final directory = await getApplicationDocumentsDirectory();
    final dbPath = join(directory.path, dbFileName);
    final file = File(dbPath);

    // Load and decompress the gzipped database
    ByteData data = await rootBundle.load(assetPath);
    List<int> bytes = data.buffer.asUint8List();
    List<int> decompressedBytes = GZipDecoder().decodeBytes(bytes);
    await file.writeAsBytes(decompressedBytes);

    return await openDatabase(dbPath, version: 1);
  }

  /// Read once: the brands only change with the database, so with the app.
  Future<BrandTree> get brandTree =>
      _brandTree ??= _loadBrandTree().onError((Object error, stackTrace) {
        // Tried again next time
        _brandTree = null;
        Error.throwWithStackTrace(error, stackTrace);
      });

  Future<BrandTree> _loadBrandTree() async {
    final db = await instance.database;
    // The sample database has no brands
    final table = await db.rawQuery(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'brands'");
    if (table.isEmpty) return BrandTree.empty;
    return BrandTree.fromRows(
        await db.query('brands', columns: ['id', 'name', 'parent_id']));
  }

  /// Number of products of each of these brands (missing: none).
  Future<Map<int, int>> countProductsByBrand(Iterable<int> brandIds) async {
    final db = await instance.database;
    final rows = await db.rawQuery(
      'SELECT brand_id, COUNT(*) AS total FROM products '
      'WHERE brand_id IN (${brandIds.join(',')}) GROUP BY brand_id',
    );
    return {
      for (final row in rows) row['brand_id'] as int: row['total'] as int,
    };
  }

  /// What the graph of a group shows.
  Future<BrandGroupData> brandGroupData(BrandGroup group) async {
    final members = (await brandTree).membersOf(group.root);
    return (
      members: members,
      products: await countProductsByBrand(members.map((brand) => brand.id)),
    );
  }

  Future<List<Map<String, dynamic>>> queryProduct(String barcode) async {
    final db = await instance.database;
    return await db.query('products', where: 'code = ?', whereArgs: [barcode]);
  }

  /// Writes an API-sourced product into the local `products` table, replacing
  /// any existing row for [code]. Brand is always stored flat as text (never
  /// via `brand_id`) so callers don't need to maintain the brand hierarchy
  /// locally : `ProductInfoHelper` already falls back to the text `brand`
  /// column when `brand_id` is null.
  Future<void> upsertProduct({
    required String code,
    required String? name,
    required String? brand,
    required String status,
    required bool biodynamic,
    required String? problem,
    required bool hasNonVeganOldRecipe,
    required String productType,
  }) async {
    final db = await instance.database;
    await db.insert(
      'products',
      {
        'code': code,
        'name': name,
        'brand_id': null,
        'brand': brand,
        'status': status,
        'biodynamie': biodynamic ? 'Y' : null,
        'problem': problem,
        'has_non_vegan_old_receipe': hasNonVeganOldRecipe ? 1 : 0,
        'product_type': productType,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> queryProductsByCodePrefix(String prefix,
      {int limit = 3}) async {
    if (prefix.isEmpty) return [];
    final db = await instance.database;
    // Range comparison instead of LIKE so the primary-key index on code
    // is used (codes are digits only, ':' sorts right after '9').
    return await db.rawQuery(
      'SELECT p.code, p.name, p.status, p.biodynamie, '
      'COALESCE(b.name, p.brand) AS brand '
      'FROM products p '
      'LEFT JOIN brands b ON b.id = p.brand_id '
      'WHERE p.code >= ? AND p.code < ? '
      'ORDER BY p.code '
      'LIMIT ?',
      [prefix, '$prefix:', limit],
    );
  }

  Future<List<Map<String, dynamic>>> queryCosmeticByName(String name) async {
    final db = await instance.cosmeticsDatabase;
    // Escape LIKE wildcards so they are matched literally.
    final escaped = name
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return await db.rawQuery(
      'SELECT * FROM cosmetics '
      r"WHERE brand LIKE ? ESCAPE '\' "
      'ORDER BY INSTR(LOWER(brand), LOWER(?)), brand '
      'LIMIT 100',
      ['%$escaped%', name],
    );
  }
}
