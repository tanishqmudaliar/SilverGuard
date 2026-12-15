import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/sms_message.dart';
import '../models/guardian.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('silverguard.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 5,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // Main SMS table - raw storage from device
    await db.execute('''
      CREATE TABLE sms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        address TEXT NOT NULL,
        body TEXT NOT NULL,
        date INTEGER NOT NULL,
        type INTEGER NOT NULL,
        read INTEGER NOT NULL,
        service_center TEXT,
        created_at INTEGER NOT NULL,
        UNIQUE(address, date, body)
      )
    ''');

    // Unread SMS table - received + unread, has threat_score for ML
    await db.execute('''
      CREATE TABLE unread (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        address TEXT NOT NULL,
        contact_name TEXT,
        body TEXT NOT NULL,
        date INTEGER NOT NULL,
        service_center TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        threat_score REAL,
        category TEXT,
        decision TEXT,
        UNIQUE(address, date, body)
      )
    ''');

    // Read SMS table - received + read, has threat_score for ML
    await db.execute('''
      CREATE TABLE read (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        address TEXT NOT NULL,
        contact_name TEXT,
        body TEXT NOT NULL,
        date INTEGER NOT NULL,
        service_center TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        threat_score REAL,
        category TEXT,
        decision TEXT,
        UNIQUE(address, date, body)
      )
    ''');

    // Sent SMS table - sent messages, NO is_scam
    await db.execute('''
      CREATE TABLE sent (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        address TEXT NOT NULL,
        contact_name TEXT,
        body TEXT NOT NULL,
        date INTEGER NOT NULL,
        service_center TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        UNIQUE(address, date, body)
      )
    ''');

    // Guardians table - trusted contacts to alert about scams
    await db.execute('''
      CREATE TABLE guardians (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL UNIQUE,
        created_at INTEGER NOT NULL
      )
    ''');

    // Create indexes for faster queries
    await db.execute('CREATE INDEX idx_sms_address ON sms(address)');
    await db.execute('CREATE INDEX idx_sms_date ON sms(date)');
    await db.execute('CREATE INDEX idx_unread_address ON unread(address)');
    await db.execute('CREATE INDEX idx_unread_date ON unread(date)');
    await db.execute('CREATE INDEX idx_read_address ON read(address)');
    await db.execute('CREATE INDEX idx_read_date ON read(date)');
    await db.execute('CREATE INDEX idx_sent_address ON sent(address)');
    await db.execute('CREATE INDEX idx_sent_date ON sent(date)');
  }

  /// Handle database upgrades
  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE guardians (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          phone TEXT NOT NULL UNIQUE,
          created_at INTEGER NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE unread ADD COLUMN decision TEXT');
    }
    if (oldVersion < 4) {
      for (final table in ['unread', 'read']) {
        await db.execute('ALTER TABLE $table ADD COLUMN category TEXT');
        await db.execute('UPDATE $table SET threat_score = NULL');
      }
      await db.execute(
        "UPDATE unread SET decision = NULL WHERE decision = 'safe'",
      );
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE read ADD COLUMN decision TEXT');
    }
  }

  // ==================== SMS TABLE OPERATIONS ====================

  /// Insert SMS into main table (duplicates ignored)
  Future<int> insertSms(SmsMessage sms) async {
    final db = await database;
    return await db.insert(
      'sms',
      sms.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Store one provider page atomically so a retry cannot leave the raw
  /// count and mailbox listings out of sync.
  Future<void> syncSmsBatch(
    List<SmsMessage> messages,
    String? Function(String) contactName,
  ) async {
    if (messages.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final sms in messages) {
        batch.insert(
          'sms',
          sms.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        batch.insert(sms.mailbox.name, {
          'address': sms.address,
          'contact_name': contactName(sms.address),
          'date': sms.date,
          'body': sms.body,
          'service_center': sms.serviceCenter,
          'created_at': sms.createdAt,
          'updated_at': sms.createdAt,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        if (sms.mailbox == Mailbox.sent) continue;

        const identity = 'address = ? AND date = ? AND body = ?';
        final args = [sms.address, sms.date, sms.body];
        batch.update(
          'sms',
          {'read': sms.read},
          where: '$identity AND read != ?',
          whereArgs: [...args, sms.read],
        );

        // A previous sync may have placed this SMS in the other mailbox.
        // Copy any existing classification and user action before removing it.
        final target = sms.mailbox.name;
        final prior = sms.mailbox == Mailbox.read ? 'unread' : 'read';
        final matchingRow =
            '''
          FROM $prior WHERE address = $target.address
            AND date = $target.date AND body = $target.body
        ''';
        batch.rawUpdate('''
          UPDATE $target SET
            threat_score = COALESCE(threat_score, (SELECT threat_score $matchingRow)),
            category = COALESCE(category, (SELECT category $matchingRow)),
            decision = COALESCE(decision, (SELECT decision $matchingRow))
          WHERE $identity AND EXISTS (SELECT 1 $matchingRow)
        ''', args);
        batch.delete(prior, where: identity, whereArgs: args);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Get all SMS from main table
  Future<List<SmsMessage>> getAllSms() async {
    final db = await database;
    final result = await db.query('sms', orderBy: 'date DESC');
    return result.map((map) => SmsMessage.fromMap(map)).toList();
  }

  /// Get SMS count from main table
  Future<int> getSmsCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM sms');
    return result.first['count'] as int;
  }

  // ==================== UNREAD TABLE OPERATIONS ====================

  /// Insert into unread table (duplicates ignored)
  Future<int> insertUnread(UnreadSms sms) async {
    final db = await database;
    return await db.insert(
      'unread',
      sms.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Get all unread SMS
  Future<List<UnreadSms>> getAllUnread() async {
    final db = await database;
    final result = await db.query('unread', orderBy: 'date DESC');
    return result.map((map) => UnreadSms.fromMap(map)).toList();
  }

  /// Get unread count
  Future<int> getUnreadCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM unread');
    return result.first['count'] as int;
  }

  /// Commit the model output and automatic decision together. A user decision
  /// survives reclassification, and only the first pending update can alert.
  Future<bool> saveClassification({
    required Mailbox mailbox,
    required int id,
    required double score,
    required SmsCategory category,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final changed = await txn.update(
        mailbox.name,
        {
          'threat_score': score,
          'category': category.name,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ? AND threat_score IS NULL',
        whereArgs: [id],
      );
      if (changed == 0 || mailbox != Mailbox.unread) return false;
      if (score < 0.5) {
        await txn.update(
          'unread',
          {'decision': 'safe'},
          where: 'id = ? AND decision IS NULL',
          whereArgs: [id],
        );
        return false;
      }
      final row = await txn.query(
        'unread',
        columns: ['decision'],
        where: 'id = ?',
        whereArgs: [id],
      );
      return row.single['decision'] == null;
    });
  }

  /// Get unchecked unread SMS (threat_score IS NULL)
  Future<List<UnreadSms>> getUncheckedUnread() async {
    final db = await database;
    final result = await db.query(
      'unread',
      where: 'threat_score IS NULL',
      orderBy: 'date ASC', // Oldest first so newest ends up on top of stack
    );
    return result.map((map) => UnreadSms.fromMap(map)).toList();
  }

  /// Get unread SMS with pending decision (decision IS NULL and threat_score >= 0.50)
  /// Used by NotificationService for periodic scam alerts
  Future<List<UnreadSms>> getPendingUnreadAlerts() async {
    final db = await database;
    final result = await db.query(
      'unread',
      where:
          'decision IS NULL AND threat_score IS NOT NULL AND threat_score >= 0.50',
      orderBy: 'date DESC',
    );
    return result.map((map) => UnreadSms.fromMap(map)).toList();
  }

  // ==================== READ TABLE OPERATIONS ====================

  /// Insert into read table (duplicates ignored)
  Future<int> insertRead(ReadSms sms) async {
    final db = await database;
    return await db.insert(
      'read',
      sms.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Get all read SMS
  Future<List<ReadSms>> getAllRead() async {
    final db = await database;
    final result = await db.query('read', orderBy: 'date DESC');
    return result.map((map) => ReadSms.fromMap(map)).toList();
  }

  /// Get read count
  Future<int> getReadCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM read');
    return result.first['count'] as int;
  }

  /// Get unchecked read SMS (threat_score IS NULL)
  Future<List<ReadSms>> getUncheckedRead() async {
    final db = await database;
    final result = await db.query(
      'read',
      where: 'threat_score IS NULL',
      orderBy: 'date ASC', // Oldest first so newest ends up on top of stack
    );
    return result.map((map) => ReadSms.fromMap(map)).toList();
  }

  // ==================== DECISION OPERATIONS ====================

  /// Update decision in unread table
  Future<int> updateUnreadDecision(int id, String decision) async {
    final db = await database;
    return await db.update(
      'unread',
      {
        'decision': decision,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==================== SENT TABLE OPERATIONS ====================

  /// Insert into sent table (duplicates ignored)
  Future<int> insertSent(SentSms sms) async {
    final db = await database;
    return await db.insert(
      'sent',
      sms.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Get all sent SMS
  Future<List<SentSms>> getAllSent() async {
    final db = await database;
    final result = await db.query('sent', orderBy: 'date DESC');
    return result.map((map) => SentSms.fromMap(map)).toList();
  }

  /// Get sent count
  Future<int> getSentCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM sent');
    return result.first['count'] as int;
  }

  Future<InboxPage> getInboxPage(Mailbox mailbox, int requestedPage) async {
    final db = await database;
    return db.transaction((txn) async {
      final table = mailbox.name;
      final total = Sqflite.firstIntValue(
        await txn.rawQuery('SELECT COUNT(*) FROM $table'),
      )!;
      final last = InboxPage.pageCount(total);
      final number = requestedPage.clamp(1, last == 0 ? 1 : last);
      final rows = await txn.query(
        table,
        orderBy: 'date DESC, id DESC',
        limit: InboxPage.size,
        offset: (number - 1) * InboxPage.size,
      );
      return InboxPage(rows.map(InboxMessage.fromMap).toList(), number, total);
    });
  }

  // ==================== STATISTICS ====================

  /// Get database statistics with all threat levels
  Future<Map<String, int>> getStats() async {
    final db = await database;

    final rows = await db.rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM sms) AS total,
        (SELECT COUNT(*) FROM unread) AS unread,
        (SELECT COUNT(*) FROM read) AS read,
        (SELECT COUNT(*) FROM sent) AS sent,
        COUNT(*) - COUNT(threat_score) AS unchecked,
        COUNT(CASE WHEN threat_score < 0.30 THEN 1 END) AS safe,
        COUNT(CASE WHEN threat_score >= 0.30 AND threat_score < 0.50 THEN 1 END) AS uncertain,
        COUNT(CASE WHEN threat_score >= 0.50 AND threat_score < 0.70 THEN 1 END) AS suspicious,
        COUNT(CASE WHEN threat_score >= 0.70 THEN 1 END) AS scam
      FROM (
        SELECT threat_score FROM unread
        UNION ALL
        SELECT threat_score FROM read
      )
    ''');
    return rows.single.cast<String, int>();
  }

  // ==================== GUARDIANS TABLE OPERATIONS ====================

  /// Insert a guardian contact
  Future<int> insertGuardian(Guardian guardian) async {
    final db = await database;
    return await db.insert(
      'guardians',
      guardian.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Get all guardian contacts
  Future<List<Guardian>> getAllGuardians() async {
    final db = await database;
    final result = await db.query('guardians', orderBy: 'created_at DESC');
    return result.map((map) => Guardian.fromMap(map)).toList();
  }

  /// Delete a guardian contact by ID
  Future<int> deleteGuardian(int id) async {
    final db = await database;
    return await db.delete('guardians', where: 'id = ?', whereArgs: [id]);
  }

  /// Get guardian count
  Future<int> getGuardianCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM guardians');
    return result.first['count'] as int;
  }

  /// Check if a phone number already exists in guardians
  Future<bool> isGuardianExists(String phone) async {
    final db = await database;
    final result = await db.query(
      'guardians',
      where: 'phone = ?',
      whereArgs: [phone],
    );
    return result.isNotEmpty;
  }

  /// Close database
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }

  /// Delete database and reset
  Future<void> deleteDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'silverguard.db');
    await databaseFactory.deleteDatabase(path);
    _database = null;
  }
}
