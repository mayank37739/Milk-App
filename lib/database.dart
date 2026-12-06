import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'billing.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final databasesPath = await getDatabasesPath();
    _database = await openDatabase(
      join(databasesPath, 'milk_distribution.db'),
      version: 4,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE customers (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT,
            address TEXT,
            shifts TEXT NOT NULL,
            default_qty_morning REAL NOT NULL DEFAULT 0,
            default_qty_evening REAL NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'active',
            created_at TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE customer_rates (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL,
            rate_per_litre REAL NOT NULL,
            effective_from_date TEXT NOT NULL,
            FOREIGN KEY (customer_id) REFERENCES customers(id)
          )
        ''');
        await database.execute('''
          CREATE TABLE customer_billing_periods (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL,
            start_day INTEGER NOT NULL,
            end_day INTEGER NOT NULL,
            effective_from_date TEXT NOT NULL,
            FOREIGN KEY (customer_id) REFERENCES customers(id)
          )
        ''');
        await database.execute('''
          CREATE TABLE daily_entries (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL,
            date TEXT NOT NULL,
            morning_qty REAL,
            evening_qty REAL,
            rate_applied REAL NOT NULL,
            amount REAL NOT NULL,
            UNIQUE(customer_id, date),
            FOREIGN KEY (customer_id) REFERENCES customers(id)
          )
        ''');
        await database.execute('''
          CREATE TABLE payments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL,
            amount REAL NOT NULL,
            payment_date TEXT NOT NULL,
            billing_period_start TEXT NOT NULL,
            billing_period_end TEXT NOT NULL,
            note TEXT,
            FOREIGN KEY (customer_id) REFERENCES customers(id)
          )
        ''');
        await database.execute('''
          CREATE TABLE payment_allocations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            payment_id INTEGER NOT NULL,
            billing_period_start TEXT NOT NULL,
            billing_period_end TEXT NOT NULL,
            amount_allocated REAL NOT NULL,
            FOREIGN KEY (payment_id) REFERENCES payments(id)
          )
        ''');
        await database.execute(''' 
            CREATE TABLE suppliers (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL, phone TEXT, village TEXT,
              shifts TEXT NOT NULL,
              default_qty_morning REAL NOT NULL DEFAULT 0,
              default_qty_evening REAL NOT NULL DEFAULT 0,
              status TEXT NOT NULL DEFAULT 'active', created_at TEXT NOT NULL
            )
          ''');
        await database.execute(''' 
            CREATE TABLE supplier_rates (
              id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL,
              rate_per_litre REAL NOT NULL, effective_from_date TEXT NOT NULL,
              FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
            )
          ''');
        await database.execute(''' 
            CREATE TABLE supplier_billing_periods (
              id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL,
              start_day INTEGER NOT NULL, end_day INTEGER NOT NULL,
              effective_from_date TEXT NOT NULL,
              FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
            )
          ''');
        await database.execute(''' 
            CREATE TABLE collection_entries (
              id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL,
              date TEXT NOT NULL, morning_qty REAL, evening_qty REAL,
              rate_applied REAL NOT NULL, amount REAL NOT NULL,
              UNIQUE(supplier_id, date), FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
            )
          ''');
        await database.execute(''' 
            CREATE TABLE supplier_payments (
              id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL,
              amount REAL NOT NULL, payment_date TEXT NOT NULL,
              billing_period_start TEXT NOT NULL, billing_period_end TEXT NOT NULL,
              note TEXT, FOREIGN KEY (supplier_id) REFERENCES suppliers(id)
            )
          ''');
        await database.execute(''' 
            CREATE TABLE supplier_payment_allocations (
              id INTEGER PRIMARY KEY AUTOINCREMENT, payment_id INTEGER NOT NULL,
              billing_period_start TEXT NOT NULL, billing_period_end TEXT NOT NULL,
              amount_allocated REAL NOT NULL,
              FOREIGN KEY (payment_id) REFERENCES supplier_payments(id)
            )
          ''');
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await database.execute('''
            CREATE TABLE IF NOT EXISTS payment_allocations (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              payment_id INTEGER NOT NULL,
              billing_period_start TEXT NOT NULL,
              billing_period_end TEXT NOT NULL,
              amount_allocated REAL NOT NULL,
              FOREIGN KEY (payment_id) REFERENCES payments(id)
            )
          ''');
          await database.execute('''
            INSERT INTO payment_allocations
              (payment_id, billing_period_start, billing_period_end, amount_allocated)
            SELECT p.id, p.billing_period_start, p.billing_period_end, p.amount
            FROM payments p
            WHERE NOT EXISTS (
              SELECT 1 FROM payment_allocations a WHERE a.payment_id = p.id
            )
          ''');
        }
        if (oldVersion < 3) {
          await database.execute('''
            UPDATE daily_entries
            SET rate_applied = (
                  SELECT r.rate_per_litre FROM customer_rates r
                  WHERE r.customer_id = daily_entries.customer_id
                  ORDER BY r.effective_from_date DESC LIMIT 1
                ),
                amount = (
                  COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)
                ) * (
                  SELECT r.rate_per_litre FROM customer_rates r
                  WHERE r.customer_id = daily_entries.customer_id
                  ORDER BY r.effective_from_date DESC LIMIT 1
                )
            WHERE rate_applied = 0
              AND EXISTS (
                SELECT 1 FROM customer_rates r
                WHERE r.customer_id = daily_entries.customer_id
              )
          ''');
        }
        if (oldVersion < 4) {
          await database.execute(
            'CREATE TABLE IF NOT EXISTS suppliers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, village TEXT, shifts TEXT NOT NULL, default_qty_morning REAL NOT NULL DEFAULT 0, default_qty_evening REAL NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT \'active\', created_at TEXT NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE IF NOT EXISTS supplier_rates (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL, rate_per_litre REAL NOT NULL, effective_from_date TEXT NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE IF NOT EXISTS supplier_billing_periods (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL, start_day INTEGER NOT NULL, end_day INTEGER NOT NULL, effective_from_date TEXT NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE IF NOT EXISTS collection_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL, date TEXT NOT NULL, morning_qty REAL, evening_qty REAL, rate_applied REAL NOT NULL, amount REAL NOT NULL, UNIQUE(supplier_id, date))',
          );
          await database.execute(
            'CREATE TABLE IF NOT EXISTS supplier_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER NOT NULL, amount REAL NOT NULL, payment_date TEXT NOT NULL, billing_period_start TEXT NOT NULL, billing_period_end TEXT NOT NULL, note TEXT)',
          );
          await database.execute(
            'CREATE TABLE IF NOT EXISTS supplier_payment_allocations (id INTEGER PRIMARY KEY AUTOINCREMENT, payment_id INTEGER NOT NULL, billing_period_start TEXT NOT NULL, billing_period_end TEXT NOT NULL, amount_allocated REAL NOT NULL)',
          );
        }
      },
    );
    if (kIsWeb) await _seedWebDemoData(_database!);
    return _database!;
  }

  Future<void> _seedWebDemoData(Database db) async {
    final samples =
        <
          ({
            String name,
            String phone,
            String address,
            String shifts,
            double morning,
            double evening,
            double rate,
          })
        >[
          (
            name: 'Aarav Sharma',
            phone: '9876501001',
            address: 'Park Street',
            shifts: 'both',
            morning: 1.0,
            evening: 0.5,
            rate: 62,
          ),
          (
            name: 'Priya Verma',
            phone: '9876501002',
            address: 'Lake View',
            shifts: 'both',
            morning: 0.75,
            evening: 0.5,
            rate: 64,
          ),
          (
            name: 'Rohan Patel',
            phone: '9876501003',
            address: 'Station Road',
            shifts: 'morning',
            morning: 1.5,
            evening: 0,
            rate: 60,
          ),
          (
            name: 'Ananya Singh',
            phone: '9876501004',
            address: 'Green Avenue',
            shifts: 'both',
            morning: 1.0,
            evening: 1.0,
            rate: 66,
          ),
          (
            name: 'Kabir Mehta',
            phone: '9876501005',
            address: 'Market Colony',
            shifts: 'evening',
            morning: 0,
            evening: 1.0,
            rate: 63,
          ),
        ];
    final today = DateTime.now();
    final effectiveDate = dateKey(today.subtract(const Duration(days: 30)));

    await db.transaction((transaction) async {
      final customers = await transaction.rawQuery(
        'SELECT COUNT(*) AS count FROM customers',
      );
      if ((customers.first['count'] as int) != 0) return;

      for (final sample in samples) {
        final customerId = await transaction.insert('customers', {
          'name': sample.name,
          'phone': sample.phone,
          'address': sample.address,
          'shifts': sample.shifts,
          'default_qty_morning': sample.morning,
          'default_qty_evening': sample.evening,
          'created_at': today.toIso8601String(),
        });
        await transaction.insert('customer_rates', {
          'customer_id': customerId,
          'rate_per_litre': sample.rate,
          'effective_from_date': effectiveDate,
        });
        await transaction.insert('customer_billing_periods', {
          'customer_id': customerId,
          'start_day': 1,
          'end_day': 31,
          'effective_from_date': effectiveDate,
        });

        for (var daysAgo = 3; daysAgo >= 0; daysAgo--) {
          final date = dateKey(today.subtract(Duration(days: daysAgo)));
          final morningQty = sample.shifts == 'evening'
              ? null
              : sample.morning * (daysAgo.isEven ? 1 : 0.9);
          final eveningQty = sample.shifts == 'morning'
              ? null
              : sample.evening * (daysAgo.isEven ? 1 : 0.8);
          final total = (morningQty ?? 0) + (eveningQty ?? 0);
          await transaction.insert('daily_entries', {
            'customer_id': customerId,
            'date': date,
            'morning_qty': morningQty,
            'evening_qty': eveningQty,
            'rate_applied': sample.rate,
            'amount': total * sample.rate,
          });
        }
      }
    });
  }

  Future<Map<String, dynamic>> exportBackup() async {
    final db = await database;
    const tables = [
      'customers',
      'customer_rates',
      'customer_billing_periods',
      'daily_entries',
      'payments',
      'payment_allocations',
      'suppliers',
      'supplier_rates',
      'supplier_billing_periods',
      'collection_entries',
      'supplier_payments',
      'supplier_payment_allocations',
    ];
    final data = <String, dynamic>{
      'format': 'milk_app_backup',
      'version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'tables': <String, dynamic>{},
    };
    final exportedTables = data['tables'] as Map<String, dynamic>;
    for (final table in tables) {
      exportedTables[table] = await db.query(table);
    }
    return data;
  }

  Future<void> restoreBackup(Map<String, dynamic> backup) async {
    _validateBackup(backup);
    final tables = backup['tables'] as Map<String, dynamic>;
    final db = await database;
    await db.transaction((transaction) async {
      final customerIds = <int, int>{};
      final supplierIds = <int, int>{};
      final customerPaymentIds = <int, int>{};
      final supplierPaymentIds = <int, int>{};

      Future<int> mergePerson(String table, Map row, Map<int, int> ids) async {
        final sourceId = row['id']! as int;
        final existing = await transaction.query(
          table,
          columns: ['id'],
          where: 'name = ?',
          whereArgs: [row['name']],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          final targetId = existing.first['id']! as int;
          ids[sourceId] = targetId;
          await transaction.update(
            table,
            {'status': row['status'] ?? 'active'},
            where: 'id = ?',
            whereArgs: [targetId],
          );
          return targetId;
        }
        final values = Map<String, Object?>.from(row)..remove('id');
        final targetId = await transaction.insert(table, values);
        ids[sourceId] = targetId;
        return targetId;
      }

      for (final row in (tables['customers'] as List).cast<Map>()) {
        await mergePerson('customers', row, customerIds);
      }
      for (final row in (tables['suppliers'] as List).cast<Map>()) {
        await mergePerson('suppliers', row, supplierIds);
      }

      Future<void> mergeRows(
        String table,
        List rows,
        String foreignKey,
        Map<int, int> ids,
      ) async {
        for (final rawRow in rows.cast<Map>()) {
          final row = Map<String, Object?>.from(rawRow)..remove('id');
          final sourceForeignId = row[foreignKey]! as int;
          final targetForeignId = ids[sourceForeignId];
          if (targetForeignId == null) continue;
          row[foreignKey] = targetForeignId;
          await transaction.insert(table, row);
        }
      }

      await mergeRows(
        'customer_rates',
        tables['customer_rates'] as List,
        'customer_id',
        customerIds,
      );
      await mergeRows(
        'customer_billing_periods',
        tables['customer_billing_periods'] as List,
        'customer_id',
        customerIds,
      );
      await mergeRows(
        'supplier_rates',
        tables['supplier_rates'] as List,
        'supplier_id',
        supplierIds,
      );
      await mergeRows(
        'supplier_billing_periods',
        tables['supplier_billing_periods'] as List,
        'supplier_id',
        supplierIds,
      );

      for (final rawRow in (tables['daily_entries'] as List).cast<Map>()) {
        final row = Map<String, Object?>.from(rawRow)
          ..remove('id')
          ..update('customer_id', (value) => customerIds[value as int]);
        if (row['customer_id'] == null) continue;
        await transaction.insert(
          'daily_entries',
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final rawRow in (tables['collection_entries'] as List).cast<Map>()) {
        final row = Map<String, Object?>.from(rawRow)
          ..remove('id')
          ..update('supplier_id', (value) => supplierIds[value as int]);
        if (row['supplier_id'] == null) continue;
        await transaction.insert(
          'collection_entries',
          row,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      for (final rawRow in (tables['payments'] as List).cast<Map>()) {
        final row = Map<String, Object?>.from(rawRow)
          ..remove('id')
          ..update('customer_id', (value) => customerIds[value as int]);
        if (row['customer_id'] == null) continue;
        final existing = await transaction.query(
          'payments',
          columns: ['id'],
          where:
              'customer_id = ? AND amount = ? AND payment_date = ? AND '
              'billing_period_start = ? AND billing_period_end = ?',
          whereArgs: [
            row['customer_id'],
            row['amount'],
            row['payment_date'],
            row['billing_period_start'],
            row['billing_period_end'],
          ],
          limit: 1,
        );
        final targetId = existing.isNotEmpty
            ? existing.first['id']! as int
            : await transaction.insert('payments', row);
        customerPaymentIds[rawRow['id']! as int] = targetId;
      }
      for (final rawRow in (tables['supplier_payments'] as List).cast<Map>()) {
        final row = Map<String, Object?>.from(rawRow)
          ..remove('id')
          ..update('supplier_id', (value) => supplierIds[value as int]);
        if (row['supplier_id'] == null) continue;
        final existing = await transaction.query(
          'supplier_payments',
          columns: ['id'],
          where:
              'supplier_id = ? AND amount = ? AND payment_date = ? AND '
              'billing_period_start = ? AND billing_period_end = ?',
          whereArgs: [
            row['supplier_id'],
            row['amount'],
            row['payment_date'],
            row['billing_period_start'],
            row['billing_period_end'],
          ],
          limit: 1,
        );
        final targetId = existing.isNotEmpty
            ? existing.first['id']! as int
            : await transaction.insert('supplier_payments', row);
        supplierPaymentIds[rawRow['id']! as int] = targetId;
      }

      Future<void> mergeAllocations(
        String table,
        List rows,
        Map<int, int> paymentIds,
      ) async {
        for (final rawRow in rows.cast<Map>()) {
          final row = Map<String, Object?>.from(rawRow)
            ..remove('id')
            ..update('payment_id', (value) => paymentIds[value as int]);
          if (row['payment_id'] == null) continue;
          final exists = await transaction.query(
            table,
            columns: ['id'],
            where:
                'payment_id = ? AND billing_period_start = ? AND '
                'billing_period_end = ? AND amount_allocated = ?',
            whereArgs: [
              row['payment_id'],
              row['billing_period_start'],
              row['billing_period_end'],
              row['amount_allocated'],
            ],
            limit: 1,
          );
          if (exists.isEmpty) await transaction.insert(table, row);
        }
      }

      await mergeAllocations(
        'payment_allocations',
        tables['payment_allocations'] as List,
        customerPaymentIds,
      );
      await mergeAllocations(
        'supplier_payment_allocations',
        tables['supplier_payment_allocations'] as List,
        supplierPaymentIds,
      );
    });
  }

  void _validateBackup(Map<String, dynamic> backup) {
    if (backup['format'] != 'milk_app_backup' || backup['version'] != 1) {
      throw const FormatException('Unsupported backup format');
    }
    final tables = backup['tables'];
    const requiredTables = [
      'customers',
      'customer_rates',
      'customer_billing_periods',
      'daily_entries',
      'payments',
      'payment_allocations',
      'suppliers',
      'supplier_rates',
      'supplier_billing_periods',
      'collection_entries',
      'supplier_payments',
      'supplier_payment_allocations',
    ];
    if (tables is! Map<String, dynamic> ||
        requiredTables.any((table) => tables[table] is! List)) {
      throw const FormatException('Backup is missing required tables');
    }
  }

  Future<List<Map<String, Object?>>> activeCustomers() async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT c.*,
        (SELECT rate_per_litre FROM customer_rates r
         WHERE r.customer_id = c.id ORDER BY effective_from_date DESC LIMIT 1) AS current_rate,
        (SELECT date FROM daily_entries e
         WHERE e.customer_id = c.id AND e.date = ? LIMIT 1) AS entered_date
        ,(SELECT start_day FROM customer_billing_periods p
          WHERE p.customer_id = c.id ORDER BY effective_from_date DESC LIMIT 1) AS billing_start_day
        ,(SELECT end_day FROM customer_billing_periods p
          WHERE p.customer_id = c.id ORDER BY effective_from_date DESC LIMIT 1) AS billing_end_day
      FROM customers c WHERE c.status = 'active' ORDER BY c.name
    ''',
      [dateKey(DateTime.now())],
    );
  }

  Future<List<Map<String, Object?>>> customerEntryRows(String date) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT c.*,
        (SELECT rate_per_litre FROM customer_rates r
         WHERE r.customer_id = c.id AND r.effective_from_date <= ?
         ORDER BY effective_from_date DESC LIMIT 1) AS current_rate,
        e.id AS entry_id, e.morning_qty AS entry_morning_qty,
        e.evening_qty AS entry_evening_qty
      FROM customers c
      LEFT JOIN daily_entries e
        ON e.customer_id = c.id AND e.date = ?
      WHERE c.status = 'active'
      ORDER BY c.name
      ''',
      [date, date],
    );
  }

  Future<int> saveCustomer({
    required String name,
    String? phone,
    String? address,
    required String shifts,
    required double morningQuantity,
    required double eveningQuantity,
    required double rate,
    required int billingStart,
    required int billingEnd,
  }) async {
    final db = await database;
    final today = dateKey(DateTime.now());
    return db.transaction((transaction) async {
      final customerId = await transaction.insert('customers', {
        'name': name.trim(),
        'phone': phone?.trim(),
        'address': address?.trim(),
        'shifts': shifts,
        'default_qty_morning': morningQuantity,
        'default_qty_evening': eveningQuantity,
        'created_at': DateTime.now().toIso8601String(),
      });
      await transaction.insert('customer_rates', {
        'customer_id': customerId,
        'rate_per_litre': rate,
        'effective_from_date': today,
      });
      await transaction.insert('customer_billing_periods', {
        'customer_id': customerId,
        'start_day': billingStart,
        'end_day': billingEnd,
        'effective_from_date': today,
      });
      return customerId;
    });
  }

  Future<void> updateCustomer({
    required int customerId,
    required String name,
    String? phone,
    String? address,
    required String shifts,
    required double morningQuantity,
    required double eveningQuantity,
    required double rate,
    required int billingStart,
    required int billingEnd,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      await transaction.update(
        'customers',
        {
          'name': name.trim(),
          'phone': phone?.trim(),
          'address': address?.trim(),
          'shifts': shifts,
          'default_qty_morning': morningQuantity,
          'default_qty_evening': eveningQuantity,
        },
        where: 'id = ?',
        whereArgs: [customerId],
      );
      final today = dateKey(DateTime.now());
      final rates = await transaction.query(
        'customer_rates',
        columns: ['id'],
        where: 'customer_id = ?',
        whereArgs: [customerId],
        orderBy: 'effective_from_date DESC',
        limit: 1,
      );
      if (rates.isEmpty) {
        await transaction.insert('customer_rates', {
          'customer_id': customerId,
          'rate_per_litre': rate,
          'effective_from_date': today,
        });
      } else {
        await transaction.update(
          'customer_rates',
          {'rate_per_litre': rate},
          where: 'id = ?',
          whereArgs: [rates.first['id']],
        );
      }
      final periods = await transaction.query(
        'customer_billing_periods',
        columns: ['id'],
        where: 'customer_id = ?',
        whereArgs: [customerId],
        orderBy: 'effective_from_date DESC',
        limit: 1,
      );
      if (periods.isEmpty) {
        await transaction.insert('customer_billing_periods', {
          'customer_id': customerId,
          'start_day': billingStart,
          'end_day': billingEnd,
          'effective_from_date': today,
        });
      } else {
        await transaction.update(
          'customer_billing_periods',
          {'start_day': billingStart, 'end_day': billingEnd},
          where: 'id = ?',
          whereArgs: [periods.first['id']],
        );
      }
    });
  }

  Future<void> deleteCustomer(int customerId) async {
    final db = await database;
    await db.update(
      'customers',
      {'status': 'inactive'},
      where: 'id = ?',
      whereArgs: [customerId],
    );
  }

  Future<Map<String, Object?>?> rateFor(int customerId, String date) async {
    final db = await database;
    final rows = await db.query(
      'customer_rates',
      where: 'customer_id = ? AND effective_from_date <= ?',
      whereArgs: [customerId, date],
      orderBy: 'effective_from_date DESC',
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first;
    final latest = await db.query(
      'customer_rates',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'effective_from_date DESC',
      limit: 1,
    );
    return latest.isEmpty ? null : latest.first;
  }

  Future<Map<String, Object?>?> billingConfigFor(
    int customerId,
    String date,
  ) async {
    final db = await database;
    final rows = await db.query(
      'customer_billing_periods',
      where: 'customer_id = ? AND effective_from_date <= ?',
      whereArgs: [customerId, date],
      orderBy: 'effective_from_date DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<BillingCycle?> cycleContaining(
    int customerId,
    DateTime reference,
  ) async {
    final config = await billingConfigFor(customerId, dateKey(reference));
    if (config == null) return null;
    return cycleBoundsFor(
      reference,
      config['start_day']! as int,
      config['end_day']! as int,
    );
  }

  Future<DateTime?> firstActivityDate(int customerId) async {
    final db = await database;
    final entryRows = await db.query(
      'daily_entries',
      columns: ['date'],
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'date ASC',
      limit: 1,
    );
    if (entryRows.isNotEmpty) {
      return DateTime.parse(entryRows.first['date']! as String);
    }

    final customerRows = await db.query(
      'customers',
      columns: ['created_at'],
      where: 'id = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (customerRows.isEmpty) return null;
    return DateTime.parse(customerRows.first['created_at']! as String);
  }

  Future<List<BillingCycle>> cyclesForCustomer(
    int customerId, {
    DateTime? through,
  }) async {
    final first = await firstActivityDate(customerId);
    if (first == null) return [];
    final targetDate = through ?? DateTime.now();
    if (first.isAfter(targetDate)) return [];

    var cycle = await cycleContaining(customerId, first);
    final target = await cycleContaining(customerId, targetDate);
    if (cycle == null || target == null) return [];

    final cycles = <BillingCycle>[];
    for (var index = 0; index < 600 && cycle != null; index++) {
      if (!cycle.end.isBefore(first)) cycles.add(cycle);
      if (cycle.start == target.start && cycle.end == target.end) break;
      if (cycle.start.isAfter(target.end)) break;
      cycle = await cycleContaining(customerId, nextCycleReference(cycle));
    }
    return cycles;
  }

  Future<Map<String, num>> cycleSummary(
    int customerId,
    BillingCycle cycle,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS days,
        COALESCE(SUM(COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)), 0) AS litres,
        COALESCE(SUM(amount), 0) AS amount
      FROM daily_entries
      WHERE customer_id = ? AND date >= ? AND date <= ?
    ''',
      [customerId, dateKey(cycle.start), dateKey(cycle.end)],
    );
    final row = rows.first;
    return {
      'days': (row['days'] as num?) ?? 0,
      'litres': (row['litres'] as num?) ?? 0,
      'amount': (row['amount'] as num?) ?? 0,
    };
  }

  Future<void> saveEntry({
    required int customerId,
    required String date,
    double? morningQty,
    double? eveningQty,
  }) async {
    final db = await database;
    final rateRow = await rateFor(customerId, date);
    final rate = (rateRow?['rate_per_litre'] as num?)?.toDouble() ?? 0;
    final total = (morningQty ?? 0) + (eveningQty ?? 0);
    await db.insert('daily_entries', {
      'customer_id': customerId,
      'date': date,
      'morning_qty': morningQty,
      'evening_qty': eveningQty,
      'rate_applied': rate,
      'amount': total * rate,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateEntryQuantities({
    required int entryId,
    double? morningQty,
    double? eveningQty,
  }) async {
    final db = await database;
    final rows = await db.query(
      'daily_entries',
      columns: ['rate_applied', 'date', 'customer_id'],
      where: 'id = ?',
      whereArgs: [entryId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    var rate = (rows.first['rate_applied'] as num).toDouble();
    if (rate == 0) {
      final rateRow = await rateFor(
        rows.first['customer_id']! as int,
        rows.first['date']! as String,
      );
      rate = (rateRow?['rate_per_litre'] as num?)?.toDouble() ?? 0;
    }
    final total = (morningQty ?? 0) + (eveningQty ?? 0);
    await db.update(
      'daily_entries',
      {
        'morning_qty': morningQty,
        'evening_qty': eveningQty,
        'rate_applied': rate,
        'amount': total * rate,
      },
      where: 'id = ?',
      whereArgs: [entryId],
    );
  }

  Future<List<Map<String, Object?>>> dailyHistory(int customerId) async {
    final db = await database;
    return db.query(
      'daily_entries',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'date DESC',
    );
  }

  Future<List<Map<String, Object?>>> dailyHistoryForRange(
    int customerId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return db.query(
      'daily_entries',
      where: 'customer_id = ? AND date >= ? AND date <= ?',
      whereArgs: [customerId, dateKey(startDate), dateKey(endDate)],
      orderBy: 'date DESC',
    );
  }

  Future<num> paidForCycle(int customerId, BillingCycle cycle) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(a.amount_allocated), 0) AS paid
      FROM payment_allocations a
      JOIN payments p ON p.id = a.payment_id
      WHERE p.customer_id = ? AND a.billing_period_start = ?
        AND a.billing_period_end = ?
    ''',
      [customerId, dateKey(cycle.start), dateKey(cycle.end)],
    );
    return (rows.first['paid'] as num?) ?? 0;
  }

  Future<Map<String, num>> cycleStatus(
    int customerId,
    BillingCycle cycle,
  ) async {
    final summary = await cycleSummary(customerId, cycle);
    final paid = await paidForCycle(customerId, cycle);
    final amount = summary['amount']!;
    final remaining = (amount - paid) > 0 ? amount - paid : 0;
    final rateRow = await rateFor(customerId, dateKey(DateTime.now()));
    final rate = (rateRow?['rate_per_litre'] as num?)?.toDouble() ?? 0;
    return {
      'days': summary['days']!,
      'litres': summary['litres']!,
      'amount': amount,
      'paid': paid,
      'remaining': remaining,
      'remaining_litres': rate > 0 ? remaining / rate : 0,
    };
  }

  Future<List<Map<String, Object?>>> pendingCycles(int customerId) async {
    final result = <Map<String, Object?>>[];
    for (final cycle in await cyclesForCustomer(customerId)) {
      final status = await cycleStatus(customerId, cycle);
      if (status['remaining']! > 0) {
        result.add({'cycle': cycle, ...status});
      }
    }
    final current = await cycleContaining(customerId, DateTime.now());
    if (current != null &&
        !result.any(
          (item) =>
              (item['cycle']! as BillingCycle).start == current.start &&
              (item['cycle']! as BillingCycle).end == current.end,
        )) {
      final status = await cycleStatus(customerId, current);
      if (status['remaining']! > 0) {
        result.add({'cycle': current, ...status});
      }
    }
    return result;
  }

  Future<num> totalPendingFor(int customerId) async {
    final pending = await pendingCycles(customerId);
    return pending.fold<num>(
      0,
      (total, cycle) => total + (cycle['remaining']! as num),
    );
  }

  Future<void> recordPayment({
    required int customerId,
    required num amount,
    required DateTime date,
    BillingCycle? startingCycle,
    String? note,
  }) async {
    if (amount <= 0) return;
    final pending = await pendingCycles(customerId);
    final current = await cycleContaining(customerId, date);
    if (current == null) return;
    final startIndex = startingCycle == null
        ? 0
        : pending.indexWhere((item) {
            final cycle = item['cycle']! as BillingCycle;
            return cycle.start == startingCycle.start &&
                cycle.end == startingCycle.end;
          });
    final cyclesToAllocate = startIndex < 0
        ? pending
        : pending.sublist(startIndex);

    var remainingPayment = amount.toDouble();
    final db = await database;
    await db.transaction((transaction) async {
      final paymentId = await transaction.insert('payments', {
        'customer_id': customerId,
        'amount': amount,
        'payment_date': dateKey(date),
        'billing_period_start': dateKey(current.start),
        'billing_period_end': dateKey(current.end),
        'note': note,
      });
      for (final item in cyclesToAllocate) {
        if (remainingPayment <= 0) break;
        final cycle = item['cycle']! as BillingCycle;
        final allocation =
            remainingPayment < (item['remaining']! as num).toDouble()
            ? remainingPayment
            : (item['remaining']! as num).toDouble();
        await transaction.insert('payment_allocations', {
          'payment_id': paymentId,
          'billing_period_start': dateKey(cycle.start),
          'billing_period_end': dateKey(cycle.end),
          'amount_allocated': allocation,
        });
        remainingPayment -= allocation;
      }
      if (remainingPayment > 0) {
        await transaction.insert('payment_allocations', {
          'payment_id': paymentId,
          'billing_period_start': dateKey(current.start),
          'billing_period_end': dateKey(current.end),
          'amount_allocated': remainingPayment,
        });
      }
    });
  }

  Future<List<Map<String, Object?>>> paymentHistory(int customerId) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT p.id, p.payment_date, p.amount AS payment_amount,
        a.id AS allocation_id, a.billing_period_start,
        a.billing_period_end, a.amount_allocated
      FROM payments p
      JOIN payment_allocations a ON a.payment_id = p.id
      WHERE p.customer_id = ?
      ORDER BY p.payment_date DESC, p.id DESC, a.id ASC
    ''',
      [customerId],
    );
  }

  Future<void> updatePayment({
    required int paymentId,
    required int customerId,
    required num amount,
    required DateTime paymentDate,
    BillingCycle? startingCycle,
  }) async {
    final db = await database;
    await db.delete(
      'payment_allocations',
      where: 'payment_id = ?',
      whereArgs: [paymentId],
    );
    await db.delete('payments', where: 'id = ?', whereArgs: [paymentId]);
    await recordPayment(
      customerId: customerId,
      amount: amount,
      date: paymentDate,
      startingCycle: startingCycle,
    );
  }

  Future<bool> deletePayment(int paymentId) async {
    final db = await database;
    return db.transaction((transaction) async {
      await transaction.delete(
        'payment_allocations',
        where: 'payment_id = ?',
        whereArgs: [paymentId],
      );
      final deleted = await transaction.delete(
        'payments',
        where: 'id = ?',
        whereArgs: [paymentId],
      );
      return deleted > 0;
    });
  }

  Future<List<Map<String, Object?>>> pendingBalancesForActiveCustomers() async {
    final balances = <Map<String, Object?>>[];
    for (final customer in await activeCustomers()) {
      final pending = await totalPendingFor(customer['id']! as int);
      if (pending > 0) balances.add({...customer, 'pending': pending});
    }
    balances.sort(
      (a, b) => (b['pending']! as num).compareTo(a['pending']! as num),
    );
    return balances;
  }

  Future<Map<String, num>> summaryFor(String date) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS customers, COALESCE(SUM(COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)), 0) AS litres,
        COALESCE(SUM(amount), 0) AS value FROM daily_entries WHERE date = ?
    ''',
      [date],
    );
    final row = rows.first;
    return {
      'customers': (row['customers'] as num?) ?? 0,
      'litres': (row['litres'] as num?) ?? 0,
      'value': (row['value'] as num?) ?? 0,
    };
  }

  Future<Map<String, Object?>> distributionReportForRange(
    String startDate,
    String endDate,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT c.name,
        COUNT(e.id) AS days,
        COALESCE(SUM(COALESCE(e.morning_qty, 0) + COALESCE(e.evening_qty, 0)), 0) AS litres,
        COALESCE(SUM(e.amount), 0) AS value
      FROM daily_entries e
      JOIN customers c ON c.id = e.customer_id
      WHERE e.date >= ? AND e.date <= ?
      GROUP BY e.customer_id, c.name
      ORDER BY litres DESC, c.name ASC
      ''',
      [startDate, endDate],
    );
    final totals = await db.rawQuery(
      '''
      SELECT COUNT(DISTINCT customer_id) AS customers,
        COALESCE(SUM(COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)), 0) AS litres,
        COALESCE(SUM(amount), 0) AS value
      FROM daily_entries
      WHERE date >= ? AND date <= ?
      ''',
      [startDate, endDate],
    );
    return {'rows': rows, 'totals': totals.first};
  }

  Future<List<Map<String, Object?>>> activeSuppliers() async {
    final db = await database;
    return db.rawQuery('''
      SELECT s.*,
        (SELECT rate_per_litre FROM supplier_rates r WHERE r.supplier_id = s.id ORDER BY effective_from_date DESC LIMIT 1) AS current_rate,
        (SELECT start_day FROM supplier_billing_periods p WHERE p.supplier_id = s.id ORDER BY effective_from_date DESC LIMIT 1) AS billing_start_day,
        (SELECT end_day FROM supplier_billing_periods p WHERE p.supplier_id = s.id ORDER BY effective_from_date DESC LIMIT 1) AS billing_end_day
      FROM suppliers s WHERE s.status = 'active' ORDER BY s.name
    ''');
  }

  Future<List<Map<String, Object?>>> supplierEntryRows(String date) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT s.*,
        e.id AS entry_id, e.morning_qty AS entry_morning_qty, e.evening_qty AS entry_evening_qty
      FROM suppliers s LEFT JOIN collection_entries e ON e.supplier_id = s.id AND e.date = ?
      WHERE s.status = 'active' ORDER BY s.name
    ''',
      [date],
    );
  }

  Future<int> saveSupplier({
    required String name,
    String? phone,
    String? village,
    required String shifts,
    required double morningQuantity,
    required double eveningQuantity,
    required double rate,
    required int billingStart,
    required int billingEnd,
  }) async {
    final db = await database;
    final today = dateKey(DateTime.now());
    return db.transaction((tx) async {
      final id = await tx.insert('suppliers', {
        'name': name.trim(),
        'phone': phone?.trim(),
        'village': village?.trim(),
        'shifts': shifts,
        'default_qty_morning': morningQuantity,
        'default_qty_evening': eveningQuantity,
        'created_at': DateTime.now().toIso8601String(),
      });
      await tx.insert('supplier_rates', {
        'supplier_id': id,
        'rate_per_litre': rate,
        'effective_from_date': today,
      });
      await tx.insert('supplier_billing_periods', {
        'supplier_id': id,
        'start_day': billingStart,
        'end_day': billingEnd,
        'effective_from_date': today,
      });
      return id;
    });
  }

  Future<void> updateSupplier({
    required int supplierId,
    required String name,
    String? phone,
    String? village,
    required String shifts,
    required double morningQuantity,
    required double eveningQuantity,
    required double rate,
    required int billingStart,
    required int billingEnd,
  }) async {
    final db = await database;
    final today = dateKey(DateTime.now());
    await db.transaction((tx) async {
      await tx.update(
        'suppliers',
        {
          'name': name.trim(),
          'phone': phone?.trim(),
          'village': village?.trim(),
          'shifts': shifts,
          'default_qty_morning': morningQuantity,
          'default_qty_evening': eveningQuantity,
        },
        where: 'id = ?',
        whereArgs: [supplierId],
      );
      await tx.insert('supplier_rates', {
        'supplier_id': supplierId,
        'rate_per_litre': rate,
        'effective_from_date': today,
      });
      await tx.insert('supplier_billing_periods', {
        'supplier_id': supplierId,
        'start_day': billingStart,
        'end_day': billingEnd,
        'effective_from_date': today,
      });
    });
  }

  Future<bool> deleteSupplier(int supplierId) async {
    final db = await database;
    return await db.update(
          'suppliers',
          {'status': 'inactive'},
          where: 'id = ?',
          whereArgs: [supplierId],
        ) >
        0;
  }

  Future<Map<String, Object?>?> supplierRateFor(
    int supplierId,
    String date,
  ) async {
    final db = await database;
    final rows = await db.query(
      'supplier_rates',
      where: 'supplier_id = ? AND effective_from_date <= ?',
      whereArgs: [supplierId, date],
      orderBy: 'effective_from_date DESC',
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first;
    final latest = await db.query(
      'supplier_rates',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
      orderBy: 'effective_from_date DESC',
      limit: 1,
    );
    return latest.isEmpty ? null : latest.first;
  }

  Future<BillingCycle?> supplierCycleContaining(
    int supplierId,
    DateTime reference,
  ) async {
    final db = await database;
    final rows = await db.query(
      'supplier_billing_periods',
      where: 'supplier_id = ? AND effective_from_date <= ?',
      whereArgs: [supplierId, dateKey(reference)],
      orderBy: 'effective_from_date DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return cycleBoundsFor(
      reference,
      rows.first['start_day']! as int,
      rows.first['end_day']! as int,
    );
  }

  Future<void> saveCollectionEntry({
    required int supplierId,
    required String date,
    double? morningQty,
    double? eveningQty,
  }) async {
    final db = await database;
    final rate =
        ((await supplierRateFor(supplierId, date))?['rate_per_litre'] as num?)
            ?.toDouble() ??
        0;
    final total = (morningQty ?? 0) + (eveningQty ?? 0);
    await db.insert('collection_entries', {
      'supplier_id': supplierId,
      'date': date,
      'morning_qty': morningQty,
      'evening_qty': eveningQty,
      'rate_applied': rate,
      'amount': total * rate,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> supplierHistory(int supplierId) async {
    final db = await database;
    return db.query(
      'collection_entries',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
      orderBy: 'date DESC',
    );
  }

  Future<List<Map<String, Object?>>> supplierHistoryForRange(
    int supplierId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return db.query(
      'collection_entries',
      where: 'supplier_id = ? AND date >= ? AND date <= ?',
      whereArgs: [supplierId, dateKey(startDate), dateKey(endDate)],
      orderBy: 'date DESC',
    );
  }

  Future<void> updateCollectionEntry({
    required int entryId,
    double? morningQty,
    double? eveningQty,
  }) async {
    final db = await database;
    final rows = await db.query(
      'collection_entries',
      columns: ['rate_applied'],
      where: 'id = ?',
      whereArgs: [entryId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final rate = (rows.first['rate_applied'] as num).toDouble();
    final total = (morningQty ?? 0) + (eveningQty ?? 0);
    await db.update(
      'collection_entries',
      {
        'morning_qty': morningQty,
        'evening_qty': eveningQty,
        'amount': total * rate,
      },
      where: 'id = ?',
      whereArgs: [entryId],
    );
  }

  Future<List<Map<String, Object?>>> supplierPaymentHistory(
    int supplierId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''SELECT p.id, p.payment_date, p.amount AS payment_amount, a.billing_period_start, a.billing_period_end, a.amount_allocated FROM supplier_payments p JOIN supplier_payment_allocations a ON a.payment_id = p.id WHERE p.supplier_id = ? ORDER BY p.payment_date DESC, p.id DESC, a.id ASC''',
      [supplierId],
    );
  }

  Future<bool> deleteSupplierPayment(int paymentId) async {
    final db = await database;
    return db.transaction((tx) async {
      await tx.delete(
        'supplier_payment_allocations',
        where: 'payment_id = ?',
        whereArgs: [paymentId],
      );
      return await tx.delete(
            'supplier_payments',
            where: 'id = ?',
            whereArgs: [paymentId],
          ) >
          0;
    });
  }

  Future<void> updateSupplierPayment({
    required int paymentId,
    required int supplierId,
    required num amount,
    required DateTime date,
    required BillingCycle startingCycle,
  }) async {
    await deleteSupplierPayment(paymentId);
    await recordSupplierPayment(
      supplierId: supplierId,
      amount: amount,
      date: date,
      startingCycle: startingCycle,
    );
  }

  Future<Map<String, num>> supplierCycleSummary(
    int supplierId,
    BillingCycle cycle,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''SELECT COUNT(*) AS days, COALESCE(SUM(COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)), 0) AS litres, COALESCE(SUM(amount), 0) AS amount FROM collection_entries WHERE supplier_id = ? AND date >= ? AND date <= ?''',
      [supplierId, dateKey(cycle.start), dateKey(cycle.end)],
    );
    final row = rows.first;
    return {
      'days': (row['days'] as num?) ?? 0,
      'litres': (row['litres'] as num?) ?? 0,
      'amount': (row['amount'] as num?) ?? 0,
    };
  }

  Future<num> supplierPaidForCycle(int supplierId, BillingCycle cycle) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''SELECT COALESCE(SUM(a.amount_allocated), 0) AS paid FROM supplier_payment_allocations a JOIN supplier_payments p ON p.id = a.payment_id WHERE p.supplier_id = ? AND a.billing_period_start = ? AND a.billing_period_end = ?''',
      [supplierId, dateKey(cycle.start), dateKey(cycle.end)],
    );
    return (rows.first['paid'] as num?) ?? 0;
  }

  Future<Map<String, num>> supplierCycleStatus(
    int supplierId,
    BillingCycle cycle,
  ) async {
    final summary = await supplierCycleSummary(supplierId, cycle);
    final paid = await supplierPaidForCycle(supplierId, cycle);
    final amount = summary['amount']!;
    return {
      'days': summary['days']!,
      'litres': summary['litres']!,
      'amount': amount,
      'paid': paid,
      'remaining': (amount - paid) > 0 ? amount - paid : 0,
    };
  }

  Future<List<BillingCycle>> supplierCycles(int supplierId) async {
    final db = await database;
    final first = await db.query(
      'collection_entries',
      columns: ['date'],
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
      orderBy: 'date ASC',
      limit: 1,
    );
    final created = first.isEmpty
        ? await db.query(
            'suppliers',
            columns: ['created_at'],
            where: 'id = ?',
            whereArgs: [supplierId],
            limit: 1,
          )
        : first;
    if (created.isEmpty) return [];
    final start = DateTime.parse(
      created.first[first.isEmpty ? 'created_at' : 'date']! as String,
    );
    final target = DateTime.now();
    var cycle = await supplierCycleContaining(supplierId, start);
    final targetCycle = await supplierCycleContaining(supplierId, target);
    if (cycle == null || targetCycle == null) return [];
    final result = <BillingCycle>[];
    for (var i = 0; i < 600 && cycle != null; i++) {
      if (!cycle.end.isBefore(start)) result.add(cycle);
      if (cycle.start == targetCycle.start && cycle.end == targetCycle.end)
        break;
      cycle = await supplierCycleContaining(
        supplierId,
        nextCycleReference(cycle),
      );
    }
    return result;
  }

  Future<List<Map<String, Object?>>> supplierPendingCycles(
    int supplierId,
  ) async {
    final result = <Map<String, Object?>>[];
    for (final cycle in await supplierCycles(supplierId)) {
      final status = await supplierCycleStatus(supplierId, cycle);
      if (status['remaining']! > 0) result.add({'cycle': cycle, ...status});
    }
    if (result.isEmpty) {
      final entries = await supplierHistory(supplierId);
      if (entries.isNotEmpty) {
        final date = DateTime.parse(entries.first['date']! as String);
        final cycle = BillingCycle(start: date, end: date);
        final status = await supplierCycleStatus(supplierId, cycle);
        if (status['remaining']! > 0) {
          result.add({'cycle': cycle, ...status});
        }
      }
    }
    return result;
  }

  Future<void> recordSupplierPayment({
    required int supplierId,
    required num amount,
    required DateTime date,
    BillingCycle? startingCycle,
  }) async {
    if (amount <= 0) return;
    final pending = await supplierPendingCycles(supplierId);
    final current = await supplierCycleContaining(supplierId, date);
    if (current == null) return;
    final startIndex = startingCycle == null
        ? 0
        : pending.indexWhere(
            (item) =>
                (item['cycle']! as BillingCycle).start == startingCycle.start &&
                (item['cycle']! as BillingCycle).end == startingCycle.end,
          );
    final selected = startIndex < 0 ? pending : pending.sublist(startIndex);
    var remaining = amount.toDouble();
    final db = await database;
    await db.transaction((tx) async {
      final paymentId = await tx.insert('supplier_payments', {
        'supplier_id': supplierId,
        'amount': amount,
        'payment_date': dateKey(date),
        'billing_period_start': dateKey(current.start),
        'billing_period_end': dateKey(current.end),
      });
      for (final item in selected) {
        if (remaining <= 0) break;
        final cycle = item['cycle']! as BillingCycle;
        final allocation = remaining < (item['remaining']! as num).toDouble()
            ? remaining
            : (item['remaining']! as num).toDouble();
        await tx.insert('supplier_payment_allocations', {
          'payment_id': paymentId,
          'billing_period_start': dateKey(cycle.start),
          'billing_period_end': dateKey(cycle.end),
          'amount_allocated': allocation,
        });
        remaining -= allocation;
      }
      if (remaining > 0)
        await tx.insert('supplier_payment_allocations', {
          'payment_id': paymentId,
          'billing_period_start': dateKey(current.start),
          'billing_period_end': dateKey(current.end),
          'amount_allocated': remaining,
        });
    });
  }

  Future<Map<String, num>> collectionSummaryFor(String date) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS suppliers, COALESCE(SUM(COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)), 0) AS litres, COALESCE(SUM(amount), 0) AS value FROM collection_entries WHERE date = ?',
      [date],
    );
    final row = rows.first;
    return {
      'suppliers': (row['suppliers'] as num?) ?? 0,
      'litres': (row['litres'] as num?) ?? 0,
      'value': (row['value'] as num?) ?? 0,
    };
  }

  Future<Map<String, Object?>> collectionReportForRange(
    String startDate,
    String endDate,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT s.name,
        COUNT(e.id) AS days,
        COALESCE(SUM(COALESCE(e.morning_qty, 0) + COALESCE(e.evening_qty, 0)), 0) AS litres,
        COALESCE(SUM(e.amount), 0) AS value
      FROM collection_entries e
      JOIN suppliers s ON s.id = e.supplier_id
      WHERE e.date >= ? AND e.date <= ?
      GROUP BY e.supplier_id, s.name
      ORDER BY litres DESC, s.name ASC
      ''',
      [startDate, endDate],
    );
    final totals = await db.rawQuery(
      '''
      SELECT COUNT(DISTINCT supplier_id) AS suppliers,
        COALESCE(SUM(COALESCE(morning_qty, 0) + COALESCE(evening_qty, 0)), 0) AS litres,
        COALESCE(SUM(amount), 0) AS value
      FROM collection_entries
      WHERE date >= ? AND date <= ?
      ''',
      [startDate, endDate],
    );
    return {'rows': rows, 'totals': totals.first};
  }
}

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
