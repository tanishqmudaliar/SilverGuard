import 'dart:async';

import 'package:flutter/material.dart';

import 'pages/inbox_view.dart';
import 'pages/settings_page.dart';
import 'services/database_helper.dart';
import 'services/notification_service.dart';
import 'services/permission_service.dart';
import 'services/scam_processor_service.dart';
import 'services/sms_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SilverGuard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BCD4),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  bool _checking = true;
  bool _granted = false;
  bool _openingSettings = false;
  bool _initializing = false;
  bool _listening = false;
  bool _ready = false;
  bool _syncing = false;
  bool _overview = false;
  int _revision = 0;
  int _statsRequest = 0;
  Map<String, int> _stats = {};
  Timer? _refresh;
  String? _serviceError;
  bool _statsFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAccess();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openingSettings) {
      _openingSettings = false;
      _checkAccess();
    }
  }

  Future<void> _checkAccess({bool request = false}) async {
    setState(() => _checking = true);
    try {
      final granted = request
          ? await PermissionService.requestAllPermissions()
          : await PermissionService.areAllPermissionsGranted();
      if (!mounted) return;
      setState(() => _granted = granted);
      if (granted) {
        await _startServices();
      } else if (request &&
          await PermissionService.isAnyPermissionPermanentlyDenied()) {
        if (!mounted) return;
        final open = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Allow access in Settings'),
            content: const Text(
              'Open SilverGuard’s app permissions to enable SMS monitoring.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Open settings'),
              ),
            ],
          ),
        );
        if (open == true) {
          _openingSettings = true;
          await PermissionService.openSettings();
        }
      }
    } catch (_) {
      if (mounted) _notice('Couldn’t check permissions. Please try again.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _startServices() async {
    if (_initializing || _ready) return;
    final processor = ScamProcessorService.instance;
    setState(() {
      _initializing = true;
      _serviceError = null;
    });
    try {
      if (!_listening) {
        SmsService.instance.onNewSmsReceived = (_) => _scheduleRefresh();
        SmsService.instance.startListeningForIncomingSms();
        _listening = true;
      }
      await NotificationService.instance.initialize();
      await processor.initialize();
      if (!mounted) return;
      processor.onItemProcessed = (_, _, _) => _scheduleRefresh();
      await processor.startProcessing();
      if (!mounted) return;
      NotificationService.instance.startPeriodicCheck();
      setState(() => _ready = true);
    } catch (e) {
      debugPrint('Monitoring initialization failed: $e');
      if (mounted) setState(() => _serviceError = 'Monitoring unavailable');
    } finally {
      if (mounted) {
        setState(() => _initializing = false);
        _refreshInbox();
      }
    }
  }

  void _scheduleRefresh() {
    if (!mounted || (_refresh?.isActive ?? false)) return;
    _refresh = Timer(const Duration(seconds: 1), _refreshInbox);
  }

  void _refreshInbox() {
    if (!mounted) return;
    setState(() => _revision++);
    if (_overview) _loadStats();
  }

  Future<void> _loadStats() async {
    final request = ++_statsRequest;
    try {
      final stats = await SmsService.instance.getStats();
      if (mounted && request == _statsRequest) {
        setState(() {
          _stats = stats;
          _statsFailed = false;
        });
      }
    } catch (_) {
      if (mounted && request == _statsRequest) {
        setState(() => _statsFailed = true);
      }
    }
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final counts = await SmsService.instance.fetchAndStoreAllSms();
      await ScamProcessorService.instance.reloadUncheckedMessages();
      if (mounted) {
        _refreshInbox();
        _notice('Inbox synced · ${counts['total']} device messages');
      }
    } catch (_) {
      if (mounted) _notice('Sync failed. Check SMS access and try again.');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    SmsService.instance.onNewSmsReceived = null;
    ScamProcessorService.instance.onItemProcessed = null;
    ScamProcessorService.instance.stopProcessing();
    NotificationService.instance.stopPeriodicCheck();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SilverGuard'),
        actions: [
          IconButton(
            tooltip: 'Guardian and alert settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: !_granted
            ? _accessPanel()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                _ready
                                    ? Icons.shield_outlined
                                    : Icons.info_outline,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _serviceError ??
                                      (_ready
                                          ? 'Monitoring active'
                                          : 'Starting monitoring…'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_serviceError != null)
                          TextButton(
                            onPressed: _startServices,
                            child: const Text('Retry'),
                          ),
                        TextButton.icon(
                          onPressed: _syncing || _initializing ? null : _sync,
                          icon: const Icon(Icons.sync),
                          label: Text(_syncing ? 'Syncing…' : 'Sync SMS'),
                        ),
                      ],
                    ),
                  ),
                  if (_syncing) const LinearProgressIndicator(),
                  Expanded(
                    child: IndexedStack(
                      index: _overview ? 1 : 0,
                      children: [
                        InboxView(
                          revision: _revision,
                          loadPage: DatabaseHelper.instance.getInboxPage,
                        ),
                        if (_statsFailed)
                          Center(
                            child: TextButton(
                              onPressed: _loadStats,
                              child: const Text('Retry loading overview'),
                            ),
                          )
                        else if (_stats.isEmpty)
                          const Center(child: CircularProgressIndicator())
                        else
                          ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text(
                                'Scan overview',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 12),
                              _buildStatsCard(),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: !_granted
          ? null
          : NavigationBar(
              selectedIndex: _overview ? 1 : 0,
              onDestinationSelected: (index) {
                setState(() => _overview = index == 1);
                if (_overview) _loadStats();
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.inbox_outlined),
                  selectedIcon: Icon(Icons.inbox),
                  label: 'Messages',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights),
                  label: 'Overview',
                ),
              ],
            ),
    );
  }

  Widget _accessPanel() {
    if (_checking) return const Center(child: CircularProgressIndicator());
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shield_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 20),
            Text(
              'Set up SMS protection',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Allow SMS, phone, contacts and notifications to scan messages on this device and receive scam alerts.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _checkAccess(request: true),
              child: const Text('Grant permissions'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCard() {
    final totalReceived = _stats['unread']! + _stats['read']!;
    final checked = totalReceived - _stats['unchecked']!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: Column(
        children: [
          _buildStatRow('Total SMS', '${_stats['total']}', Icons.message),
          const Divider(color: Color(0xFF333333), height: 24),
          Row(
            children: [
              Expanded(
                child: _buildStatBadge(
                  'Received',
                  '${_stats['unread']! + _stats['read']!}',
                  const Color(0xFF00D4FF),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatBadge(
                  'Analyzed',
                  '$checked',
                  const Color(0xFF4CAF50),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatBadge(
                  'Threats',
                  '${_stats['suspicious']! + _stats['scam']!}',
                  (_stats['suspicious']! + _stats['scam']!) > 0
                      ? const Color(0xFFF44336)
                      : const Color(0xFF888888),
                ),
              ),
            ],
          ),
          const Divider(color: Color(0xFF333333), height: 24),
          // AI Analysis Progress
          Row(
            children: [
              Icon(
                checked == totalReceived ? Icons.check_circle : Icons.sync,
                color: checked == totalReceived
                    ? const Color(0xFF4CAF50)
                    : const Color(0xFF00D4FF),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'AI Analyzed: $checked / $totalReceived',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              if (_stats['unchecked']! > 0) ...[
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF9E9E9E).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_stats['unchecked']} pending',
                    style: const TextStyle(
                      color: Color(0xFF9E9E9E),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          // Threat Level Breakdown
          Row(
            children: [
              Expanded(
                child: _buildThreatBadge(
                  'SAFE',
                  _stats['safe']!,
                  const Color(0xFF4CAF50),
                  Icons.verified_user,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildThreatBadge(
                  'UNCERTAIN',
                  _stats['uncertain']!,
                  const Color(0xFFFFC107),
                  Icons.help_outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildThreatBadge(
                  'SUSPICIOUS',
                  _stats['suspicious']!,
                  const Color(0xFFFF9800),
                  Icons.warning_amber,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildThreatBadge(
                  'SCAM',
                  _stats['scam']!,
                  const Color(0xFFF44336),
                  Icons.dangerous,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThreatBadge(
    String label,
    int count,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: count > 0 ? 0.15 : 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: count > 0 ? 0.4 : 0.1),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: color.withValues(alpha: count > 0 ? 1.0 : 0.4),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: color.withValues(alpha: count > 0 ? 1.0 : 0.5),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    color: count > 0 ? Colors.white : Colors.white38,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF00D4FF), size: 20),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildStatBadge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 11),
          ),
        ],
      ),
    );
  }
}
