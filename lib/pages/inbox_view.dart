import 'package:flutter/material.dart';

import '../models/sms_message.dart';

class InboxView extends StatefulWidget {
  const InboxView({super.key, required this.revision, required this.loadPage});

  final int revision;
  final Future<InboxPage> Function(Mailbox, int) loadPage;

  @override
  State<InboxView> createState() => _InboxViewState();
}

class _InboxViewState extends State<InboxView> {
  Mailbox _mailbox = Mailbox.unread;
  final _numbers = <Mailbox, int>{};
  final _scroll = ScrollController();
  InboxPage? _page;
  bool _failed = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(InboxView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final page = await widget.loadPage(_mailbox, _numbers[_mailbox] ?? 1);
      if (!mounted || request != _request) return;
      setState(() {
        _numbers[_mailbox] = page.number;
        _page = page;
        _failed = false;
      });
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  void _navigate(Mailbox box, int number) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _mailbox = box;
      _numbers[box] = number;
      _page = null;
      _failed = false;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SegmentedButton<Mailbox>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            segments: [
              for (final box in Mailbox.values)
                ButtonSegment(value: box, label: Text(box.label)),
            ],
            selected: {_mailbox},
            onSelectionChanged: (boxes) =>
                _navigate(boxes.single, _numbers[boxes.single] ?? 1),
          ),
        ),
        if (_failed)
          Expanded(
            child: Center(
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Couldn’t load messages. Retry'),
              ),
            ),
          )
        else if (page == null)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (page.total == 0)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.inbox_outlined, size: 40),
                  const SizedBox(height: 12),
                  Text('No ${_mailbox.label.toLowerCase()} messages'),
                ],
              ),
            ),
          )
        else ...[
          Expanded(
            child: ListView.separated(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: page.messages.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => _messageTile(page.messages[i]),
            ),
          ),
          const Divider(height: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: 'Previous page',
                icon: const Icon(Icons.chevron_left),
                onPressed: page.number > 1
                    ? () => _navigate(_mailbox, page.number - 1)
                    : null,
              ),
              Flexible(
                child: Text(
                  'Page ${page.number} of ${page.pages} · ${page.total} messages',
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Next page',
                icon: const Icon(Icons.chevron_right),
                onPressed: page.number < page.pages
                    ? () => _navigate(_mailbox, page.number + 1)
                    : null,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _messageTile(InboxMessage sms) {
    final colors = Theme.of(context).colorScheme;
    final local = MaterialLocalizations.of(context);
    final date = local.formatShortDate(sms.date);
    final time = local.formatTimeOfDay(
      TimeOfDay.fromDateTime(sms.date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final score = sms.threatScore;
    final flagged = score != null && score >= 0.50;
    final label = _mailbox == Mailbox.sent
        ? 'Sent'
        : sms.category?.label ?? 'Awaiting scan';
    final decision = switch (sms.decision) {
      'reported' => ' · Reported',
      'dismissed' => ' · Dismissed',
      _ => '',
    };
    final status = '$label$decision';
    final sender = sms.sender.isEmpty ? 'Unknown sender' : sms.sender;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      title: Text(
        sender,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(sms.body, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 5),
          Text(
            '$status · $date',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: flagged ? colors.error : colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(sender, style: Theme.of(context).textTheme.titleLarge),
                if (sms.address.isNotEmpty && sms.address != sender)
                  Text(sms.address),
                Text('$date · $time'),
                const Divider(height: 28),
                SelectableText(sms.body),
                const Divider(height: 28),
                Text(status),
                if (score != null)
                  Text('Scam probability ${(score * 100).toStringAsFixed(1)}%'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
