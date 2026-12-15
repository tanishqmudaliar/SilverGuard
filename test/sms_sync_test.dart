import 'dart:io';

import 'package:another_telephony/telephony.dart' as sms;
import 'package:flutter_test/flutter_test.dart';
import 'package:silverguard/models/sms_message.dart';
import 'package:silverguard/services/contacts_service.dart';
import 'package:silverguard/services/database_helper.dart';
import 'package:silverguard/services/sms_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Contacts extends Fake implements ContactsService {
  @override
  bool get isLoaded => true;

  @override
  String? getContactName(String address) => null;
}

class _Device extends Fake implements sms.Telephony {
  final List<int> inbox;
  final List<int> sent;
  bool read = false;
  final batches = <int>[];

  _Device({required this.inbox, required this.sent});

  @override
  Future<List<sms.SmsMessage>> getInboxSms({
    List<sms.SmsColumn> columns = const [],
    sms.SmsFilter? filter,
    List<sms.OrderBy>? sortOrder,
  }) async => _query(inbox, columns, filter);

  @override
  Future<List<sms.SmsMessage>> getSentSms({
    List<sms.SmsColumn> columns = const [],
    sms.SmsFilter? filter,
    List<sms.OrderBy>? sortOrder,
  }) async => _query(sent, columns, filter);

  List<sms.SmsMessage> _query(
    List<int> ids,
    List<sms.SmsColumn> columns,
    sms.SmsFilter? filter,
  ) {
    if (filter == null) {
      expect(columns, [sms.SmsColumn.ID]);
      return [
        for (final id in ids) sms.SmsMessage.fromMap({'_id': '$id'}, columns),
      ];
    }
    final bounds = filter.selectionArgs.map(int.parse).toList();
    final rows = [
      for (final id in ids)
        if (id >= bounds.first && id <= bounds.last)
          sms.SmsMessage.fromMap({
            'address': 'Example',
            'body': 'Message $id',
            'date': '1700000000000',
            'read': read ? '1' : '0',
          }, columns),
    ];
    batches.add(rows.length);
    return rows;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseHelper.instance;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('silverguard-test-');
    databaseFactory = databaseFactoryFfiNoIsolate;
    await databaseFactory.setDatabasesPath(folder.path);
    addTearDown(() async {
      await db.close();
      await folder.delete(recursive: true);
    });
  });

  test(
    'imports all 6,864 incoming and 107 sent SMS across sparse IDs',
    () async {
      final device = _Device(
        inbox: List.generate(6864, (i) => 20000 - i * 2),
        sent: List.generate(107, (i) => 19999 - i * 2),
      );
      final service = SmsService.forTesting(device, _Contacts());
      final counts = await service.fetchAndStoreAllSms();
      expect(counts, {'total': 6971, 'unread': 6864, 'read': 0, 'sent': 107});
      expect(device.batches, [...List.filled(27, 250), 114, 107]);
      expect(await service.getCounts(), counts);
      final lastPage = await db.getInboxPage(Mailbox.unread, 275);
      expect(lastPage.pages, 275);
      expect(lastPage.messages, hasLength(14));
      expect((await db.getInboxPage(Mailbox.sent, 5)).messages, hasLength(7));
    },
  );

  test(
    'repeat sync moves an SMS once and retains its classification and decision',
    () async {
      final device = _Device(inbox: [1], sent: []);
      final service = SmsService.forTesting(device, _Contacts());
      await service.fetchAndStoreAllSms();
      final id = (await db.getAllUnread()).single.id!;
      await db.saveClassification(
        mailbox: Mailbox.unread,
        id: id,
        score: 0.9,
        category: SmsCategory.scam,
      );
      await db.updateUnreadDecision(id, 'dismissed');
      for (final read in [true, true, false]) {
        device.read = read;
        final counts = await service.fetchAndStoreAllSms();
        expect(await service.getCounts(), counts);
        expect((await db.getAllSms()).single.read, read ? 1 : 0);
        final page = await db.getInboxPage(
          read ? Mailbox.read : Mailbox.unread,
          1,
        );
        final message = page.messages.single;
        expect(message.decision, 'dismissed');
        expect(message.category, SmsCategory.scam);
        expect(message.threatScore, 0.9);
        expect(await db.getPendingUnreadAlerts(), isEmpty);
      }
    },
  );
}
