import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:another_telephony/telephony.dart' as telephony;
import '../models/sms_message.dart';
import 'database_helper.dart';
import 'contacts_service.dart';
import 'scam_processor_service.dart';

/// Background message handler - MUST be top-level function
/// Called by Android when SMS arrives while app is in background
@pragma('vm:entry-point')
void backgroundMessageHandler(telephony.SmsMessage message) async {
  debugPrint('>>> BACKGROUND SMS RECEIVED: ${message.address}');
  debugPrint('>>> BACKGROUND SMS BODY: ${message.body}');
  // Note: Can't access SmsService.instance here reliably
  // The foreground handler will pick it up when app resumes
}

class SmsService {
  static final SmsService instance = SmsService._(
    telephony.Telephony.instance,
    ContactsService.instance,
  );
  final telephony.Telephony _telephony;
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final ContactsService _contactsService;
  final ScamProcessorService _scamProcessor = ScamProcessorService.instance;

  /// Callback for when new SMS is received (for UI updates)
  Function(telephony.SmsMessage)? onNewSmsReceived;

  SmsService._(this._telephony, this._contactsService);

  @visibleForTesting
  SmsService.forTesting(telephony.Telephony provider, ContactsService contacts)
    : this._(provider, contacts);

  /// Initialize contacts before fetching SMS
  Future<void> initializeContacts() async {
    await _contactsService.loadContacts();
  }

  /// Fetch all SMS from inbox and store in all tables (sms, unread, read, sent)
  Future<Map<String, int>> fetchAndStoreAllSms() async {
    if (!_contactsService.isLoaded) await initializeContacts();

    final counts = {'total': 0, 'unread': 0, 'read': 0, 'sent': 0};
    for (final isSent in [false, true]) {
      final query = isSent ? _telephony.getSentSms : _telephony.getInboxSms;
      // Snapshot sorted provider IDs first. Sparse IDs and equal timestamps
      // cannot shift page boundaries, and message bodies stay in small batches.
      const id = telephony.SmsColumn.ID;
      final ids = await query(
        columns: [id],
        sortOrder: [telephony.OrderBy(id)],
      );
      const batchSize = 250;
      for (var start = 0; start < ids.length; start += batchSize) {
        final end = math.min(start + batchSize, ids.length) - 1;
        final range = telephony.SmsFilter.where(id)
            .greaterThanOrEqualTo(ids[end].id!.toString())
            .and(id)
            .lessThanOrEqualTo(ids[start].id!.toString());
        final messages = await query(
          columns: const [
            telephony.SmsColumn.ADDRESS,
            telephony.SmsColumn.BODY,
            telephony.SmsColumn.DATE,
            telephony.SmsColumn.READ,
          ],
          filter: range,
        );
        final now = DateTime.now().millisecondsSinceEpoch;
        final batch = <SmsMessage>[];
        for (final message in messages) {
          final sms = SmsMessage(
            address: message.address ?? '',
            body: message.body ?? '',
            date: message.date ?? now,
            type: isSent ? 2 : 1,
            read: message.read == true ? 1 : 0,
            createdAt: now,
          );
          batch.add(sms);
          final mailbox = sms.mailbox.name;
          counts[mailbox] = counts[mailbox]! + 1;
        }
        await _dbHelper.syncSmsBatch(batch, _contactsService.getContactName);
        counts['total'] = counts['total']! + batch.length;
      }
    }
    return counts;
  }

  /// Start listening for incoming SMS using another_telephony
  void startListeningForIncomingSms() {
    debugPrint('SmsService: Starting SMS listener...');
    _telephony.listenIncomingSms(
      onNewMessage: _onNewSmsReceived,
      onBackgroundMessage: backgroundMessageHandler,
      listenInBackground: true,
    );
    debugPrint('SmsService: SMS listener registered successfully');
  }

  /// Handle new incoming SMS - adds to sms and unread tables
  Future<void> _onNewSmsReceived(telephony.SmsMessage message) async {
    debugPrint('>>> SMS RECEIVED: ${message.address}');
    debugPrint('>>> SMS BODY: ${message.body}');

    final now = DateTime.now().millisecondsSinceEpoch;
    final address = message.address ?? '';
    final body = message.body ?? '';
    final date = message.date ?? now;
    final serviceCenter = message.serviceCenterAddress;

    // Ensure contacts are loaded for name lookup
    if (!_contactsService.isLoaded) {
      await _contactsService.loadContacts();
    }

    // Lookup contact name
    final contactName = _contactsService.getContactName(address);
    debugPrint('>>> CONTACT NAME: $contactName');

    // Add to main sms table
    final sms = SmsMessage(
      address: address,
      body: body,
      date: date,
      type: 1, // Received
      read: 0, // Unread
      serviceCenter: serviceCenter,
      createdAt: now,
    );
    await _dbHelper.insertSms(sms);
    debugPrint('SmsService: Saved to main sms table');

    // Add to unread table (new SMS is always unread)
    final unread = UnreadSms(
      address: address,
      contactName: contactName,
      body: body,
      date: date,
      serviceCenter: serviceCenter,
      createdAt: now,
      updatedAt: now,
      threatScore: null, // Not classified yet
    );
    final insertedId = await _dbHelper.insertUnread(unread);
    debugPrint('SmsService: Saved to unread table (id: $insertedId)');

    // Push to scam processor for AI classification (highest priority)
    if (insertedId > 0 && _scamProcessor.isInitialized) {
      final unreadWithId = UnreadSms(
        id: insertedId,
        address: address,
        contactName: contactName,
        body: body,
        date: date,
        serviceCenter: serviceCenter,
        createdAt: now,
        updatedAt: now,
        threatScore: null,
      );
      _scamProcessor.pushIncoming(unreadWithId);
      debugPrint('SmsService: Pushed to scam processor');
    }

    // Notify UI callback if set
    onNewSmsReceived?.call(message);
    debugPrint('SmsService: Callback triggered');
  }

  // ==================== GETTERS ====================

  /// Get all unread SMS
  Future<List<UnreadSms>> getUnreadSms() async {
    return await _dbHelper.getAllUnread();
  }

  /// Get all read SMS
  Future<List<ReadSms>> getReadSms() async {
    return await _dbHelper.getAllRead();
  }

  /// Get all sent SMS
  Future<List<SentSms>> getSentSms() async {
    return await _dbHelper.getAllSent();
  }

  /// Get database statistics
  Future<Map<String, int>> getStats() async {
    return await _dbHelper.getStats();
  }

  /// Get counts for each table
  Future<Map<String, int>> getCounts() async {
    return {
      'total': await _dbHelper.getSmsCount(),
      'unread': await _dbHelper.getUnreadCount(),
      'read': await _dbHelper.getReadCount(),
      'sent': await _dbHelper.getSentCount(),
    };
  }
}
