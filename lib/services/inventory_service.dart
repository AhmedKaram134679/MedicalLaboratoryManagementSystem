import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../utils/service_localization.dart';
import 'audit_service.dart';
import 'database_service.dart';

class InventoryService {
  final DatabaseService _dbService = DatabaseService();

  // Fetch all inventory items
  Future<List<Map<String, dynamic>>> getAllItems() async {
    final db = await _dbService.database;
    return await db.query('inventory', orderBy: 'item_name ASC');
  }

  void _validateItem(Map<String, dynamic> item) {
    final name = (item['item_name'] as String?)?.trim();
    if (name == null || name.isEmpty) {
      throw ArgumentError('${ServiceErrorCode.inventoryNameRequired}: Inventory item name is required.');
    }

    if (!item.containsKey('quantity') || item['quantity'] == null) {
      throw ArgumentError('${ServiceErrorCode.inventoryQuantityRequired}: Inventory quantity is required.');
    }
    final qty = (item['quantity'] as num).toDouble();
    if (qty.isNaN || qty.isInfinite || qty < 0) {
      throw ArgumentError('${ServiceErrorCode.inventoryQuantityInvalid}: Inventory quantity cannot be negative or invalid: $qty');
    }

    if (!item.containsKey('min_threshold') || item['min_threshold'] == null) {
      throw ArgumentError('${ServiceErrorCode.inventoryThresholdRequired}: Inventory min_threshold is required.');
    }
    final threshold = (item['min_threshold'] as num).toDouble();
    if (threshold.isNaN || threshold.isInfinite || threshold < 0) {
      throw ArgumentError('${ServiceErrorCode.inventoryThresholdInvalid}: Inventory min_threshold cannot be negative or invalid: $threshold');
    }

    final expiry = item['expiry_date'];
    if (expiry != null && expiry.toString().trim().isNotEmpty) {
      final parsedExpiry = DateTime.tryParse(expiry.toString().trim());
      if (parsedExpiry == null) {
        throw ArgumentError('${ServiceErrorCode.inventoryExpiryInvalid}: Invalid expiry_date format: $expiry');
      }
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final expDate = DateTime(parsedExpiry.year, parsedExpiry.month, parsedExpiry.day);
      if (expDate.isBefore(today)) {
        throw ArgumentError('${ServiceErrorCode.inventoryExpiryInPast}: Expiry date cannot be in the past: $expiry');
      }
    }
  }

  // Add new item
  Future<int> addItem(Map<String, dynamic> item, {String? userName}) async {
    _validateItem(item);
    final db = await _dbService.database;
    int id = await db.insert('inventory', {
      ...item,
      'item_name': (item['item_name'] as String).trim(),
      'last_updated': DateTime.now().toIso8601String(),
    });

    await AuditService().logAction(
      action: 'Add Item: ${(item['item_name'] as String).trim()} (ID: $id)',
      dataType: 'Inventory',
      userName: userName ?? 'System',
    );
    return id;
  }

  // Update item
  Future<int> updateItem(
    int id,
    Map<String, dynamic> item, {
    String? userName,
  }) async {
    _validateItem(item);
    final db = await _dbService.database;
    int count = await db.update(
      'inventory',
      {
        ...item,
        'item_name': (item['item_name'] as String).trim(),
        'last_updated': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    await AuditService().logAction(
      action: 'Update Item: ${(item['item_name'] as String).trim()} (ID: $id)',
      dataType: 'Inventory',
      userName: userName ?? 'System',
    );
    return count;
  }

  // Delete item
  Future<int> deleteItem(int id, {String? userName}) async {
    final db = await _dbService.database;

    // Check if referenced in active test usage
    final usage = await db.query(
      'test_inventory_usage',
      where: 'inventory_id = ?',
      whereArgs: [id],
    );
    if (usage.isNotEmpty) {
      throw Exception('${ServiceErrorCode.inventoryInUse}: Cannot delete inventory item linked to active tests.');
    }

    final item = await db.query('inventory', where: 'id = ?', whereArgs: [id]);
    String itemName = item.isNotEmpty
        ? item.first['item_name'] as String
        : 'Unknown';

    int count = await db.delete('inventory', where: 'id = ?', whereArgs: [id]);

    await AuditService().logAction(
      action: 'Delete Item: $itemName (ID: $id)',
      dataType: 'Inventory',
      userName: userName ?? 'System',
    );
    return count;
  }

  // Get items with status (Safe, Warning, Critical)
  Future<List<Map<String, dynamic>>> getItemsWithStatus() async {
    final db = await _dbService.database;
    final items = await db.query('inventory');

    DateTime now = DateTime.now();

    return items.map((item) {
      String status = 'Safe';
      double quantity = (item['quantity'] as num).toDouble();
      double threshold = (item['min_threshold'] as num).toDouble();
      String? expiryStr = item['expiry_date'] as String?;

      // Check Quantity
      if (quantity <= 0) {
        status = 'Critical';
      } else if (quantity <= threshold) {
        status = 'Warning';
      }

      // Check Expiry
      if (expiryStr != null && expiryStr.isNotEmpty) {
        DateTime expiry = DateTime.parse(expiryStr);
        if (expiry.isBefore(now)) {
          status = 'Critical';
        } else if (expiry.difference(now).inDays <= 30 &&
            status != 'Critical') {
          status = 'Warning';
        }
      }

      return {...item, 'status': status};
    }).toList();
  }

  // Get alerts for ticker
  Future<List<String>> getUrgentAlerts() async {
    final items = await getItemsWithStatus();
    List<String> alerts = [];

    for (var item in items) {
      if (item['status'] == 'Critical') {
        alerts.add(
          'Critical alert: ${item['item_name']} (${item['quantity']} ${item['unit']}) - depleted or expired!',
        );
      } else if (item['status'] == 'Warning') {
        alerts.add(
          'Warning: ${item['item_name']} low stock or nearing expiry (${item['quantity']} ${item['unit']})',
        );
      }
    }

    return alerts;
  }

  // Link test to inventory item
  Future<void> linkTestToInventory(
    int testMetadataId,
    int inventoryItemId,
    double quantity,
  ) async {
    final db = await _dbService.database;
    await db.insert('test_inventory_usage', {
      'test_id': testMetadataId,
      'inventory_id': inventoryItemId,
      'quantity': quantity,
    });
  }

  // Deduct stock for a patient test atomically
  Future<void> deductStockForTest(
    int patientTestId, {
    String? userName,
    DatabaseExecutor? txn,
  }) async {
    if (txn != null) {
      await _executeStockDeduction(txn, patientTestId, userName: userName);
    } else {
      final db = await _dbService.database;
      await db.transaction((innerTxn) async {
        await _executeStockDeduction(innerTxn, patientTestId, userName: userName);
      });
    }
  }

  Future<void> _executeStockDeduction(
    DatabaseExecutor txn,
    int patientTestId, {
    String? userName,
  }) async {
    // 1. Get the patient test record and check if already deducted
    final ptRecord = await txn.query(
      'patient_tests',
      columns: ['test_id', 'inventory_deducted'],
      where: 'id = ?',
      whereArgs: [patientTestId],
    );

      if (ptRecord.isEmpty) return;

      // Check if already deducted
      if ((ptRecord.first['inventory_deducted'] as int? ?? 0) == 1) {
        return; // Skip if already done
      }

      int testMetadataId = ptRecord.first['test_id'] as int;

      // 2. Get consumption mappings
      final consumptions = await txn.query(
        'test_inventory_usage',
        where: 'test_id = ?',
        whereArgs: [testMetadataId],
      );

      if (consumptions.isEmpty) {
        await txn.update(
          'patient_tests',
          {'inventory_deducted': 1},
          where: 'id = ?',
          whereArgs: [patientTestId],
        );
        return;
      }

      final now = DateTime.now();

      // 3. Check stock availability and expiry for all items atomically
      for (var mapping in consumptions) {
        int itemId = mapping['inventory_id'] as int;
        double consumed = (mapping['quantity'] as num).toDouble();

        final itemResult = await txn.query(
          'inventory',
          where: 'id = ?',
          whereArgs: [itemId],
        );

        if (itemResult.isEmpty) {
          throw Exception('${ServiceErrorCode.inventoryItemNotFound}: Linked inventory item not found (ID: $itemId).');
        }

        final item = itemResult.first;
        String itemName = item['item_name'] as String? ?? 'Unknown Item';
        double currentQty = (item['quantity'] as num?)?.toDouble() ?? 0.0;
        String? expiryStr = item['expiry_date'] as String?;

        if (expiryStr != null && expiryStr.isNotEmpty) {
          try {
            DateTime expiry = DateTime.parse(expiryStr);
            if (expiry.isBefore(now)) {
              throw Exception('${ServiceErrorCode.inventoryItemExpired}: Inventory item $itemName is expired.');
            }
          } catch (e) {
            if (e is Exception && e.toString().contains(ServiceErrorCode.inventoryItemExpired)) {
              rethrow;
            }
          }
        }

        if (currentQty < consumed) {
          throw Exception('${ServiceErrorCode.inventoryInsufficientStock}: Insufficient stock of $itemName. Available: $currentQty, Required: $consumed');
        }

        // Atomically deduct quantity with SQL guard to prevent negative stock
        int updatedRows = await txn.rawUpdate(
          'UPDATE inventory SET quantity = quantity - ?, last_updated = ? WHERE id = ? AND quantity >= ?',
          [consumed, now.toIso8601String(), itemId, consumed],
        );

        if (updatedRows == 0) {
          throw Exception('${ServiceErrorCode.inventoryInsufficientStock}: Stock deduction failed; insufficient quantity of $itemName.');
        }

        // Log the deduction through AuditService inside the same transaction
        await AuditService().logAction(
          txn: txn,
          userName: userName,
          action: 'Stock Deduction',
          actionCode: AuditActionCode.inventoryStockDeducted,
          params: {
            'quantity': consumed,
            'itemName': itemName,
            'patientTestId': patientTestId,
          },
          dataType: 'Inventory',
          details:
              'Automatically deducted $consumed ($itemName) for patient test #$patientTestId',
        );
      }

      // 4. Mark as deducted in patient_tests WITHIN the transaction
      await txn.update(
        'patient_tests',
        {'inventory_deducted': 1},
        where: 'id = ?',
        whereArgs: [patientTestId],
      );
  }

  // Restore stock for a patient test atomically (e.g. upon unapproval or reversion)
  Future<void> restoreStockForTest(
    int patientTestId, {
    String? userName,
    DatabaseExecutor? txn,
  }) async {
    if (txn != null) {
      await _executeStockRestoration(txn, patientTestId, userName: userName);
    } else {
      final db = await _dbService.database;
      await db.transaction((innerTxn) async {
        await _executeStockRestoration(innerTxn, patientTestId, userName: userName);
      });
    }
  }

  Future<void> _executeStockRestoration(
    DatabaseExecutor txn,
    int patientTestId, {
    String? userName,
  }) async {
    // 1. Get the patient test record and check if already deducted
    final ptRecord = await txn.query(
      'patient_tests',
      columns: ['test_id', 'inventory_deducted'],
      where: 'id = ?',
      whereArgs: [patientTestId],
    );

    if (ptRecord.isEmpty) return;

    // Only restore if it was actually deducted
    if ((ptRecord.first['inventory_deducted'] as int? ?? 0) != 1) {
      return;
    }

    int testMetadataId = ptRecord.first['test_id'] as int;

    // 2. Get consumption mappings
    final consumptions = await txn.query(
      'test_inventory_usage',
      where: 'test_id = ?',
      whereArgs: [testMetadataId],
    );

    final now = DateTime.now();

    // 3. Restore stock for each item atomically
    for (var mapping in consumptions) {
      int itemId = mapping['inventory_id'] as int;
      double consumed = (mapping['quantity'] as num).toDouble();

      final itemResult = await txn.query(
        'inventory',
        where: 'id = ?',
        whereArgs: [itemId],
      );

      if (itemResult.isEmpty) {
        // Inventory item was removed from table; skip quantity update
        continue;
      }

      final item = itemResult.first;
      String itemName = item['item_name'] as String? ?? 'Unknown Item';

      // Atomically restore quantity
      await txn.rawUpdate(
        'UPDATE inventory SET quantity = quantity + ?, last_updated = ? WHERE id = ?',
        [consumed, now.toIso8601String(), itemId],
      );

      // Log the restoration through AuditService inside the same transaction
      await AuditService().logAction(
        txn: txn,
        userName: userName,
        action: 'Stock Restoration',
        actionCode: AuditActionCode.inventoryStockRestored,
        params: {
          'quantity': consumed,
          'itemName': itemName,
          'patientTestId': patientTestId,
        },
        dataType: 'Inventory',
        details:
            'Automatically restored $consumed ($itemName) for patient test #$patientTestId upon unapproval',
      );
    }

    // 4. Mark inventory_deducted back to 0 in patient_tests WITHIN the transaction
    await txn.update(
      'patient_tests',
      {'inventory_deducted': 0},
      where: 'id = ?',
      whereArgs: [patientTestId],
    );
  }
}
