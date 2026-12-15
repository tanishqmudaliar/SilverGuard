import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silverguard/models/sms_message.dart';
import 'package:silverguard/pages/inbox_view.dart';

void main() {
  testWidgets('mailboxes retain their page and ignore late query results', (
    tester,
  ) async {
    final delayedRead = Completer<InboxPage>();
    Future<InboxPage> load(Mailbox box, int number) async {
      if (box == Mailbox.read) return delayedRead.future;
      if (box == Mailbox.sent) return const InboxPage([], 1, 0);
      final row = InboxMessage.fromMap({
        'address': 'Sender $number',
        'body': 'Full message $number',
        'date': 100,
        'category': 'promotional',
        'threat_score': 0.01,
      });
      return InboxPage([row], number, 26);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: InboxView(revision: 0, loadPage: load)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 2 · 26 messages'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('Sender 2'), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byType(IconButton).last).onPressed,
      isNull,
    );
    await tester.tap(find.text('Read'));
    await tester.pump();
    await tester.tap(find.text('Sent'));
    await tester.pumpAndSettle();
    delayedRead.complete(const InboxPage([], 1, 0));
    await tester.pumpAndSettle();
    expect(find.text('No sent messages'), findsOneWidget);
    await tester.tap(find.text('Unread'));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2 · 26 messages'), findsOneWidget);
    await tester.tap(find.text('Sender 2'));
    await tester.pumpAndSettle();
    expect(find.text('Scam probability 1.0%'), findsOneWidget);
  });
}
