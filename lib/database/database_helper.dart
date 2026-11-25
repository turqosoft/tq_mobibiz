

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    await _ensureTablesExist(_db!); // ✅ safety net
    return _db!;
  }

  Future<void> _ensureTablesExist(Database db) async {
    await _createItemsTable(db);
    await _createCustomersTable(db);
    await _createSyncMetaTable(db);
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'sales_ordering_app.db');

    return await openDatabase(
      path,
      version: 2, // ← must be 2, confirm this isn't still 1
      onCreate: (db, version) async {
        await _createItemsTable(db);
        await _createCustomersTable(db);
        await _createSyncMetaTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        debugPrint('DB upgrade: $oldVersion -> $newVersion');
        if (oldVersion < 2) {
          await _createCustomersTable(db);
          await _createSyncMetaTable(db);
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE items ADD COLUMN actual_qty REAL DEFAULT 0');
          await db.execute('ALTER TABLE items ADD COLUMN reserved_qty REAL DEFAULT 0');
          await db.execute('ALTER TABLE items ADD COLUMN qty_updated_at TEXT');
        }
      },
    );
  }

// database_helper.dart

  Future<void> _createItemsTable(Database db) async {
    await db.execute('''
    CREATE TABLE IF NOT EXISTS items (
      item_code TEXT PRIMARY KEY,
      item_name TEXT,
      normalized_item_code TEXT,
      actual_qty REAL DEFAULT 0,
      reserved_qty REAL DEFAULT 0,
      qty_updated_at TEXT
    )
  ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_item_name ON items(item_name)');
  }
  Future<void> updateItemQuantities(List<Map<String, dynamic>> qtyUpdates) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final u in qtyUpdates) {
      batch.update(
        'items',
        {
          'actual_qty': u['actual_qty'],
          'reserved_qty': u['reserved_qty'],
          'qty_updated_at': now,
        },
        where: 'item_code = ?',
        whereArgs: [u['item_code']],
      );
    }
    await batch.commit(noResult: true);
  }
  Future<void> _createCustomersTable(Database db) async {
    await db.execute('''
    CREATE TABLE IF NOT EXISTS customers (
      name TEXT PRIMARY KEY,
      customer_name TEXT,
      normalized_customer_name TEXT,
      extra_json TEXT
    )
  ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_customer_name ON customers(customer_name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_normalized_customer_name ON customers(normalized_customer_name)');
  }

  Future<void> _createSyncMetaTable(Database db) async {
    await db.execute('''
    CREATE TABLE IF NOT EXISTS sync_meta (
      key TEXT PRIMARY KEY,
      value TEXT
    )
  ''');
  }

// ── Customers ──

  Future<void> replaceAllCustomers(List<Map<String, dynamic>> customers) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('customers');
      final batch = txn.batch();
      for (final c in customers) {
        batch.insert('customers', c, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Map<String, dynamic>>> searchCustomersLocal(String query) async {
    final db = await database;
    final likeQuery = '%$query%';
    return await db.query(
      'customers',
      where: 'name LIKE ? OR customer_name LIKE ? OR normalized_customer_name LIKE ?',
      whereArgs: [likeQuery, likeQuery, likeQuery],
      limit: 100,
    );
  }

  Future<int> getCustomerCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM customers');
    return Sqflite.firstIntValue(result) ?? 0;
  }
  Future<void> replaceAllItems(List<Map<String, dynamic>> items) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('items');
      final batch = txn.batch();
      for (final item in items) {
        batch.insert('items', item, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }
  Future<void> setLastSyncTime(DateTime time) async {
    final db = await database;
    await db.insert(
      'sync_meta',
      {'key': 'full_sync', 'value': time.toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DateTime?> getLastSyncTime() async {
    final db = await database;
    final rows = await db.query('sync_meta', where: 'key = ?', whereArgs: ['full_sync']);
    if (rows.isEmpty) return null;
    return DateTime.tryParse(rows.first['value'] as String);
  }

  Future<int> getItemCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM items');
    return Sqflite.firstIntValue(result) ?? 0;
  }
  /// Upsert a batch of items (insert or replace by item_code)
  Future<void> upsertItems(List<Map<String, dynamic>> items) async {
    final db = await database;
    final batch = db.batch();
    for (final item in items) {
      batch.insert(
        'items',
        item,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Search locally stored items
  Future<List<Map<String, dynamic>>> searchItems(String query) async {
    final db = await database;
    final likeQuery = '%$query%';
    return await db.query(
      'items',
      where: 'item_code LIKE ? OR item_name LIKE ? OR normalized_item_code LIKE ?',
      whereArgs: [likeQuery, likeQuery, likeQuery],
      limit: 100,
    );
  }

  Future<void> clearItems() async {
    final db = await database;
    await db.delete('items');
  }
  Future<void> clearAllCache() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('items');
      await txn.delete('customers');
      await txn.delete('sync_meta');
    });
  }
}

class ConnectivityService {
  static Future<bool> isOnline() async {
    final result = await Connectivity().checkConnectivity();
    return result != ConnectivityResult.none;
  }
}