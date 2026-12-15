enum SmsCategory {
  ham('Likely legitimate'),
  promotional('Promotional'),
  commercialSpam('Commercial spam'),
  scam('Possible scam');

  const SmsCategory(this.label);
  final String label;
}

enum Mailbox {
  unread('Unread'),
  read('Read'),
  sent('Sent');

  const Mailbox(this.label);
  final String label;
}

class InboxMessage {
  final String address;
  final String sender;
  final String body;
  final DateTime date;
  final double? threatScore;
  final SmsCategory? category;
  final String? decision;

  InboxMessage.fromMap(Map<String, Object?> row)
    : address = row['address'] as String,
      sender = (row['contact_name'] ?? row['address']) as String,
      body = row['body'] as String,
      date = DateTime.fromMillisecondsSinceEpoch(row['date'] as int),
      threatScore = row['threat_score'] as double?,
      category = SmsCategory.values.asNameMap()[row['category']],
      decision = row['decision'] as String?;
}

class InboxPage {
  static const size = 25;
  final List<InboxMessage> messages;
  final int number;
  final int total;
  int get pages => pageCount(total);
  static int pageCount(int total) => (total + size - 1) ~/ size;

  const InboxPage(this.messages, this.number, this.total);
}

/// Main SMS model for storing raw SMS from device
/// This is the source table - no ML processing, just storage
class SmsMessage {
  final int? id;
  final String address;
  final String body;
  final int date;
  final int type; // 1 = received, 2 = sent
  final int read; // 0 = unread, 1 = read
  final String? serviceCenter;
  final int createdAt;

  Mailbox get mailbox {
    if (type == 2) return Mailbox.sent;
    return read == 1 ? Mailbox.read : Mailbox.unread;
  }

  SmsMessage({
    this.id,
    required this.address,
    required this.body,
    required this.date,
    required this.type,
    required this.read,
    this.serviceCenter,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'address': address,
      'body': body,
      'date': date,
      'type': type,
      'read': read,
      'service_center': serviceCenter,
      'created_at': createdAt,
    };
  }

  factory SmsMessage.fromMap(Map<String, dynamic> map) {
    return SmsMessage(
      id: map['id'] as int?,
      address: map['address'] as String,
      body: map['body'] as String,
      date: map['date'] as int,
      type: map['type'] as int,
      read: map['read'] as int,
      serviceCenter: map['service_center'] as String?,
      createdAt: map['created_at'] as int,
    );
  }
}

/// Unread SMS model - received messages that haven't been read
/// Has threat_score field for ML classification
class UnreadSms {
  final int? id;
  final String address;
  final String? contactName; // Contact name if found, null otherwise
  final String body;
  final int date;
  final String? serviceCenter;
  final int createdAt;
  final int updatedAt;
  final double? threatScore; // null = not classified, 0.0-1.0 = threat level
  final String? decision; // null = pending, 'safe', 'dismissed', 'reported'

  UnreadSms({
    this.id,
    required this.address,
    this.contactName,
    required this.body,
    required this.date,
    this.serviceCenter,
    required this.createdAt,
    required this.updatedAt,
    this.threatScore,
    this.decision,
  });

  /// Display name: contact name if available, otherwise address
  String get displayName => contactName ?? address;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'address': address,
      'contact_name': contactName,
      'body': body,
      'date': date,
      'service_center': serviceCenter,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'threat_score': threatScore,
      'decision': decision,
    };
  }

  factory UnreadSms.fromMap(Map<String, dynamic> map) {
    return UnreadSms(
      id: map['id'] as int?,
      address: map['address'] as String,
      contactName: map['contact_name'] as String?,
      body: map['body'] as String,
      date: map['date'] as int,
      serviceCenter: map['service_center'] as String?,
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
      threatScore: map['threat_score'] as double?,
      decision: map['decision'] as String?,
    );
  }
}

/// Read SMS model - received messages that have been read
/// Has threat_score field for ML classification
class ReadSms {
  final int? id;
  final String address;
  final String? contactName; // Contact name if found, null otherwise
  final String body;
  final int date;
  final String? serviceCenter;
  final int createdAt;
  final int updatedAt;
  final double? threatScore; // null = not classified, 0.0-1.0 = threat level

  ReadSms({
    this.id,
    required this.address,
    this.contactName,
    required this.body,
    required this.date,
    this.serviceCenter,
    required this.createdAt,
    required this.updatedAt,
    this.threatScore,
  });

  /// Display name: contact name if available, otherwise address
  String get displayName => contactName ?? address;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'address': address,
      'contact_name': contactName,
      'body': body,
      'date': date,
      'service_center': serviceCenter,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'threat_score': threatScore,
    };
  }

  factory ReadSms.fromMap(Map<String, dynamic> map) {
    return ReadSms(
      id: map['id'] as int?,
      address: map['address'] as String,
      contactName: map['contact_name'] as String?,
      body: map['body'] as String,
      date: map['date'] as int,
      serviceCenter: map['service_center'] as String?,
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
      threatScore: map['threat_score'] as double?,
    );
  }
}

/// Sent SMS model - messages sent by user
/// No is_scam field - we don't run ML on sent messages
class SentSms {
  final int? id;
  final String address;
  final String? contactName; // Contact name if found, null otherwise
  final String body;
  final int date;
  final String? serviceCenter;
  final int createdAt;
  final int updatedAt;

  SentSms({
    this.id,
    required this.address,
    this.contactName,
    required this.body,
    required this.date,
    this.serviceCenter,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Display name: contact name if available, otherwise address
  String get displayName => contactName ?? address;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'address': address,
      'contact_name': contactName,
      'body': body,
      'date': date,
      'service_center': serviceCenter,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory SentSms.fromMap(Map<String, dynamic> map) {
    return SentSms(
      id: map['id'] as int?,
      address: map['address'] as String,
      contactName: map['contact_name'] as String?,
      body: map['body'] as String,
      date: map['date'] as int,
      serviceCenter: map['service_center'] as String?,
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
    );
  }
}
