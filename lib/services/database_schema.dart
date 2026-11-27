import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app_log.dart';
import 'database_seeder.dart';

/// Single source of truth for fresh database schema creation, table/index DDL,
/// and `audit_logs` structured column initialization.
class DatabaseSchema {
  const DatabaseSchema();

  /// Single source of truth for creating the audit_logs table and its index.
  static Future<void> createAuditLogsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_name TEXT,
        action TEXT NOT NULL,
        action_code TEXT,
        params TEXT,
        data_type TEXT,
        details TEXT,
        timestamp TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_audit_logs_timestamp ON audit_logs(timestamp);');
  }

  /// Ensures `action_code` and `params` columns exist on pre-existing `audit_logs` tables.
  static Future<void> ensureAuditLogsStructuredColumns(DatabaseExecutor db) async {
    try {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'",
      );
      if (tables.isEmpty) return;
      final cols = await db.rawQuery('PRAGMA table_info(audit_logs)');
      final colNames = cols.map((c) => c['name']?.toString()).toSet();
      if (!colNames.contains('action_code')) {
        await db.execute('ALTER TABLE audit_logs ADD COLUMN action_code TEXT');
      }
      if (!colNames.contains('params')) {
        await db.execute('ALTER TABLE audit_logs ADD COLUMN params TEXT');
      }
    } catch (e) {
      AppLog.warning('Could not ensure structured columns on audit_logs: $e');
    }
  }

  static Future<void> onCreate(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL,
        full_name TEXT,
        force_password_change INTEGER DEFAULT 0
      )
    ''');

    // Patients table
    await db.execute('''
      CREATE TABLE patients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        daily_id INTEGER NOT NULL,
        file_no TEXT,
        name TEXT NOT NULL,
        age INTEGER,
        gender TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        whatsapp INTEGER DEFAULT 0,
        doctor_id INTEGER,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''');

    // Doctors table
    await db.execute('''
      CREATE TABLE doctors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        specialization TEXT
      )
    ''');

    // Tests metadata table
    await db.execute('''
      CREATE TABLE tests_metadata (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        department TEXT,
        normal_range_info TEXT,
        is_active INTEGER DEFAULT 1,
        template_type TEXT DEFAULT 'generic'
      )
    ''');

    // Test Fields table (for specific items in a test, e.g., WBC, RBC in CBC)
    await db.execute('''
      CREATE TABLE test_fields (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        test_metadata_id INTEGER NOT NULL,
        field_name TEXT NOT NULL,
        unit TEXT,
        default_range TEXT,
        FOREIGN KEY (test_metadata_id) REFERENCES tests_metadata (id)
      )
    ''');

    // Patient Tests table
    await db.execute('''
      CREATE TABLE patient_tests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        test_id INTEGER NOT NULL,
        sort_order INTEGER DEFAULT 0,
        total_price REAL NOT NULL,
        discount REAL DEFAULT 0,
        paid REAL DEFAULT 0,
        status TEXT DEFAULT 'Pending',
        comment TEXT,
        inventory_deducted INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT,
        FOREIGN KEY (patient_id) REFERENCES patients (id),
        FOREIGN KEY (test_id) REFERENCES tests_metadata (id)
      )
    ''');

    // Audit Logs table
    await createAuditLogsTable(db);

    // App Settings table
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    // Test Results table
    await db.execute('''
      CREATE TABLE test_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_test_id INTEGER NOT NULL,
        field_name TEXT NOT NULL,
        result_value TEXT,
        unit TEXT,
        normal_range TEXT,
        is_abnormal INTEGER DEFAULT 0,
        FOREIGN KEY (patient_test_id) REFERENCES patient_tests (id)
      )
    ''');

    // Inventory table
    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_name TEXT NOT NULL,
        category TEXT,
        quantity REAL DEFAULT 0,
        unit TEXT,
        min_threshold REAL DEFAULT 5,
        expiry_date TEXT,
        notes TEXT,
        last_updated TEXT
      )
    ''');

    // Test Inventory Usage mapping
    await db.execute('''
      CREATE TABLE test_inventory_usage (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        test_id INTEGER NOT NULL,
        inventory_id INTEGER NOT NULL,
        quantity REAL NOT NULL,
        FOREIGN KEY (test_id) REFERENCES tests_metadata (id),
        FOREIGN KEY (inventory_id) REFERENCES inventory (id)
      )
    ''');

    // Admin Requests table
    await db.execute('''
      CREATE TABLE admin_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL,
        request_type TEXT NOT NULL,
        details TEXT,
        status TEXT DEFAULT 'Pending',
        created_at TEXT NOT NULL
      )
    ''');

    // Reports table
    await db.execute('''
      CREATE TABLE reports (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        generated_by TEXT,
        generated_at TEXT NOT NULL,
        status TEXT NOT NULL,
        metadata TEXT,
        columns TEXT,
        data TEXT,
        item_count INTEGER,
        notes TEXT
      )
    ''');

    // Backup Logs table
    await db.execute('''
      CREATE TABLE backup_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        status TEXT NOT NULL,
        error_message TEXT,
        target_folder TEXT,
        trigger_type TEXT NOT NULL
      )
    ''');

    // Insert Default Admin & Sample Data
    await DatabaseSeeder.seedDefaultAdmin(db);
    await DatabaseSeeder.insertSampleData(db);

    // Create Indexes
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_patients_created_at ON patients (created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pt_status_patient ON patient_tests (status, patient_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pt_created_at ON patient_tests (created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tr_patient_test_id ON test_results (patient_test_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_inv_qty_expiry ON inventory (quantity, expiry_date)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_doctor_name ON doctors (name)',
    );
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_patient_file_no 
      ON patients (file_no) 
      WHERE file_no IS NOT NULL AND TRIM(file_no) != ''
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username_lower 
      ON users (LOWER(username))
    ''');
  }
}
