import '../core/localization/app_localizations.dart';
import '../utils/service_localization.dart';
import '../models/test_metadata_model.dart';
import 'app_log.dart';
import 'database_service.dart';

class TestService {
  final DatabaseService _dbService = DatabaseService();

  /// Validates raw price text input without silently defaulting invalid strings to 0.
  /// Allows finite non-negative prices (`>= 0`).
  static String? validatePriceInput(String? value, [AppLocalizations? l10n]) {
    if (value == null || value.trim().isEmpty) {
      return l10n?.priceRequired ?? ServiceErrorCode.testPriceInvalid;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return l10n?.invalidPriceNumber ?? ServiceErrorCode.testPriceInvalid;
    }
    if (parsed < 0) {
      return l10n?.priceMustBeNonNegative ?? ServiceErrorCode.testPriceInvalid;
    }
    return null;
  }

  Future<List<TestMetadataModel>> getAllTests() async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'tests_metadata',
      where: 'is_active = 1',
    );
    return List.generate(
      maps.length,
      (i) => TestMetadataModel.fromMap(maps[i]),
    );
  }

  Future<List<TestMetadataModel>> getAllTestsIncludingInactive() async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> maps = await db.query('tests_metadata');
    return List.generate(
      maps.length,
      (i) => TestMetadataModel.fromMap(maps[i]),
    );
  }

  Future<int> addTest(String name, double price, {String? templateType}) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('${ServiceErrorCode.testNameRequired}: Test name is required.');
    }
    if (price.isNaN || price.isInfinite || price < 0) {
      throw ArgumentError('${ServiceErrorCode.testPriceInvalid}: Test price must be a non-negative number.');
    }
    final db = await _dbService.database;
    final map = <String, dynamic>{
      'name': cleanName,
      'price': price,
      'is_active': 1,
    };
    if (templateType != null) {
      map['template_type'] = templateType;
    }
    return await db.insert('tests_metadata', map);
  }

  Future<void> updateTest(int id, String name, double price, {String? templateType}) async {
    if (id <= 0) {
      throw ArgumentError('${ServiceErrorCode.testIdInvalid}: Test ID must be a positive integer.');
    }
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('${ServiceErrorCode.testNameRequired}: Test name is required.');
    }
    if (price.isNaN || price.isInfinite || price < 0) {
      throw ArgumentError('${ServiceErrorCode.testPriceInvalid}: Test price must be a non-negative number.');
    }
    final db = await _dbService.database;
    final map = <String, dynamic>{'name': cleanName, 'price': price};
    if (templateType != null) {
      map['template_type'] = templateType;
    }
    await db.update(
      'tests_metadata',
      map,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<bool> isTestUsed(int id) async {
    final db = await _dbService.database;
    final res = await db.query(
      'patient_tests',
      where: 'test_id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return res.isNotEmpty;
  }

  Future<void> deleteTest(int id) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.delete('test_fields', where: 'test_metadata_id = ?', whereArgs: [id]);
      await txn.delete('test_inventory_usage', where: 'test_id = ?', whereArgs: [id]);
      await txn.delete('tests_metadata', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> disableTest(int id) async {
    final db = await _dbService.database;
    await db.update(
      'tests_metadata',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- Inventory Consumption ---

  Future<List<Map<String, dynamic>>> getConsumption(int testId) async {
    final db = await _dbService.database;
    return await db.rawQuery(
      '''
      SELECT tiu.*, i.item_name, i.unit
      FROM test_inventory_usage tiu
      JOIN inventory i ON tiu.inventory_id = i.id
      WHERE tiu.test_id = ?
    ''',
      [testId],
    );
  }

  Future<void> updateConsumption(
    int testId,
    List<Map<String, dynamic>> items,
  ) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      // 1. Delete existing
      await txn.delete(
        'test_inventory_usage',
        where: 'test_id = ?',
        whereArgs: [testId],
      );

      // 2. Insert new
      for (var item in items) {
        final invId = item['inventory_id'] ?? item['inventory_item_id'];
        final rawQty = item['quantity'] ?? item['quantity_consumed'];
        final qty = rawQty is num ? rawQty.toDouble() : double.tryParse(rawQty.toString());
        if (qty == null || qty.isNaN || qty.isInfinite || qty <= 0) {
          throw ArgumentError('${ServiceErrorCode.testConsumptionInvalid}: Inventory consumption quantity must be positive.');
        }
        await txn.insert('test_inventory_usage', {
          'test_id': testId,
          'inventory_id': invId,
          'quantity': qty,
        });
      }
    });
  }

  // --- Test Fields (Parameters) Management ---

  Future<List<Map<String, dynamic>>> getTestFields(int testMetadataId) async {
    final db = await _dbService.database;
    return await db.query(
      'test_fields',
      where: 'test_metadata_id = ?',
      whereArgs: [testMetadataId],
    );
  }

  Future<int> addTestField(int testMetadataId, String fieldName, String? unit, String? defaultRange) async {
    if (testMetadataId <= 0) {
      throw ArgumentError('${ServiceErrorCode.testIdInvalid}: Parent test ID must be a positive integer.');
    }
    final cleanFieldName = fieldName.trim();
    if (cleanFieldName.isEmpty) {
      throw ArgumentError('${ServiceErrorCode.testFieldNameRequired}: Field name is required.');
    }
    final db = await _dbService.database;
    return await db.insert('test_fields', {
      'test_metadata_id': testMetadataId,
      'field_name': cleanFieldName,
      'unit': unit?.trim().isEmpty == true ? null : unit?.trim(),
      'default_range': defaultRange?.trim().isEmpty == true ? null : defaultRange?.trim(),
    });
  }

  Future<void> updateTestField(int fieldId, String fieldName, String? unit, String? defaultRange) async {
    if (fieldId <= 0) {
      throw ArgumentError('${ServiceErrorCode.testFieldIdInvalid}: Field ID must be a positive integer.');
    }
    final cleanFieldName = fieldName.trim();
    if (cleanFieldName.isEmpty) {
      throw ArgumentError('${ServiceErrorCode.testFieldNameRequired}: Field name is required.');
    }
    final db = await _dbService.database;
    await db.update(
      'test_fields',
      {
        'field_name': cleanFieldName,
        'unit': unit?.trim().isEmpty == true ? null : unit?.trim(),
        'default_range': defaultRange?.trim().isEmpty == true ? null : defaultRange?.trim(),
      },
      where: 'id = ?',
      whereArgs: [fieldId],
    );
  }

  /// Checks whether any patient test results reference the given test field.
  Future<bool> isTestFieldUsed(int fieldId) async {
    final db = await _dbService.database;
    final fieldRows = await db.query(
      'test_fields',
      where: 'id = ?',
      whereArgs: [fieldId],
      limit: 1,
    );
    if (fieldRows.isEmpty) return false;

    final field = fieldRows.first;
    final testMetadataId = field['test_metadata_id'] as int;
    final fieldName = (field['field_name'] as String).trim();

    final countRes = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt
      FROM test_results tr
      JOIN patient_tests pt ON tr.patient_test_id = pt.id
      WHERE pt.test_id = ? AND LOWER(TRIM(tr.field_name)) = LOWER(?)
      ''',
      [testMetadataId, fieldName],
    );
    final count = (countRes.first.values.first as num?)?.toInt() ?? 0;
    return count > 0;
  }

  /// Deletes a test field by [fieldId].
  ///
  /// If test results reference this field:
  /// - When [cleanupOrphanedResults] is false (default), blocks deletion and throws [StateError].
  /// - When [cleanupOrphanedResults] is true, removes all referencing `test_results` in the same
  ///   atomic transaction before deleting the `test_fields` record.
  Future<void> deleteTestField(int fieldId, {bool cleanupOrphanedResults = false}) async {
    final db = await _dbService.database;
    final fieldRows = await db.query(
      'test_fields',
      where: 'id = ?',
      whereArgs: [fieldId],
      limit: 1,
    );
    if (fieldRows.isEmpty) return;

    final field = fieldRows.first;
    final testMetadataId = field['test_metadata_id'] as int;
    final fieldName = (field['field_name'] as String).trim();

    final countRes = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt
      FROM test_results tr
      JOIN patient_tests pt ON tr.patient_test_id = pt.id
      WHERE pt.test_id = ? AND LOWER(TRIM(tr.field_name)) = LOWER(?)
      ''',
      [testMetadataId, fieldName],
    );
    final count = (countRes.first.values.first as num?)?.toInt() ?? 0;

    if (count > 0 && !cleanupOrphanedResults) {
      throw StateError(
        'Cannot delete test field "$fieldName" because it is referenced by $count test result(s).',
      );
    }

    await db.transaction((txn) async {
      if (cleanupOrphanedResults && count > 0) {
        await txn.rawDelete(
          '''
          DELETE FROM test_results
          WHERE LOWER(TRIM(field_name)) = LOWER(?)
            AND patient_test_id IN (
              SELECT id FROM patient_tests WHERE test_id = ?
            )
          ''',
          [fieldName, testMetadataId],
        );
        AppLog.info('Cleaned up $count orphaned test result(s) for field "$fieldName" (testId: $testMetadataId).');
      }

      await txn.delete(
        'test_fields',
        where: 'id = ?',
        whereArgs: [fieldId],
      );
    });

    AppLog.info('Successfully deleted test field "$fieldName" (id: $fieldId).');
  }

  /// Cleans up orphaned test results whose field name no longer exists in `test_fields`
  /// for the associated test metadata.
  Future<int> cleanupOrphanedTestResults({int? testMetadataId}) async {
    final db = await _dbService.database;
    int deletedCount = 0;
    if (testMetadataId != null) {
      deletedCount = await db.rawDelete(
        '''
        DELETE FROM test_results
        WHERE patient_test_id IN (
          SELECT id FROM patient_tests WHERE test_id = ?
        )
        AND LOWER(TRIM(field_name)) NOT IN (
          SELECT LOWER(TRIM(field_name)) FROM test_fields WHERE test_metadata_id = ?
        )
        ''',
        [testMetadataId, testMetadataId],
      );
    } else {
      deletedCount = await db.rawDelete(
        '''
        DELETE FROM test_results
        WHERE patient_test_id NOT IN (SELECT id FROM patient_tests)
        OR id IN (
          SELECT tr.id FROM test_results tr
          JOIN patient_tests pt ON tr.patient_test_id = pt.id
          WHERE LOWER(TRIM(tr.field_name)) NOT IN (
            SELECT LOWER(TRIM(tf.field_name)) FROM test_fields tf WHERE tf.test_metadata_id = pt.test_id
          )
        )
        ''',
      );
    }
    if (deletedCount > 0) {
      AppLog.info('Cleaned up $deletedCount orphaned test result rows.');
    }
    return deletedCount;
  }
}
