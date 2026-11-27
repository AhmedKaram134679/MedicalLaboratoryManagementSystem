import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'user_service.dart';

/// Handles initial database seeding (default administrator account and clean
/// sample-data hook).
class DatabaseSeeder {
  const DatabaseSeeder();

  /// Inserts the default administrator account with a randomized cryptographic
  /// salt and non-blocking warning (`force_password_change = 0`).
  static Future<void> seedDefaultAdmin(
    Database db, {
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final adminPassword = await UserService.hashPasswordAsync(
      'admin',
      salt: UserService.generateRandomSalt(),
    );
    await db.insert(
      'users',
      {
        'username': 'admin',
        'password': adminPassword,
        'role': 'admin',
        'full_name': 'System Administrator',
        'force_password_change': 0,
      },
      conflictAlgorithm: conflictAlgorithm,
    );
  }

  static Future<void> insertSampleData(Database db) async {
    // Clean sample data: do not insert dummy tests or inventory
  }
}
