import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:window_manager/window_manager.dart';

import 'billing.dart';
import 'backup_service.dart';
import 'collection.dart';
import 'database.dart';
import 'services/auth_service.dart';


class MilkBuddyColors {
  static const collection = Color(0xff0f6e56);
  static const collectionFill = Color(0xffe1f5ee);
  static const collectionBorder = Color(0xff1d9e75);
  static const distribution = Color(0xff0c447c);
  static const distributionFill = Color(0xffe6f1fb);
  static const distributionBorder = Color(0xff378add);
  static const paid = Color(0xff27500a);
  static const paidFill = Color(0xffeaf3de);
  static const pending = Color(0xff854f0b);
  static const pendingFill = Color(0xfffaeeda);
  static const primaryText = Color(0xff2c2c2a);
  static const secondaryText = Color(0xff5f5e5a);
  static const page = Color(0xfff7f7f2);
  static const border = Color(0xffd3d1c7);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await AppDatabase.instance.database;
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    await windowManager.ensureInitialized();
    const windowSize = Size(400, 711);
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: windowSize,
        minimumSize: windowSize,
        maximumSize: windowSize,
        center: true,
        title: 'Milk Buddy',
      ),
      () async {
        await windowManager.show();
        await windowManager.focus();
      },
    );
  }
  runApp(const MilkApp());
}

class MilkApp extends StatelessWidget {
  const MilkApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Milk Buddy',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: MilkBuddyColors.distribution,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: MilkBuddyColors.page,
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: MilkBuddyColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(color: MilkBuddyColors.border),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: MilkBuddyColors.primaryText),
        bodyMedium: TextStyle(color: MilkBuddyColors.primaryText),
        titleLarge: TextStyle(
          color: MilkBuddyColors.primaryText,
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: MilkBuddyColors.primaryText,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: MilkBuddyColors.border),
        ),
      ),
      useMaterial3: true,
    ),
    home: const HomeShell(),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _authBusy = false;

  Future<void> _signInWithFirebase() async {
    setState(() => _authBusy = true);
    try {
      final credential = await AuthService().signInWithGoogle();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            credential == null
                ? 'Sign-in failed, please try again.'
                : 'Signed in as ${credential.user?.email}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _authBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Milk Buddy'),
      actions: [
        IconButton(
          tooltip: 'Sign in with Google',
          icon: _authBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.account_circle),
          onPressed: _authBusy ? null : _signInWithFirebase,
        ),
        IconButton(
          tooltip: 'Google Backup',
          icon: const Icon(Icons.cloud_upload),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BackupPage()),
          ),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Text('Welcome', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('Choose a module to continue.'),
        const SizedBox(height: 28),
        HomeAction(
          label: 'Collection',
          icon: Icons.local_shipping,
          subtitle: 'From villages',
          color: MilkBuddyColors.collection,
          onTap: () => _open(context, const CollectionHome()),
        ),
        HomeAction(
          label: 'Distribution',
          icon: Icons.water_drop,
          subtitle: 'To town customers',
          color: MilkBuddyColors.distribution,
          onTap: () => _open(context, const DistributionHome()),
        ),
        FutureBuilder<List<Map<String, num>>>(
          future: Future.wait([
            AppDatabase.instance.collectionSummaryFor(dateKey(DateTime.now())),
            AppDatabase.instance.summaryFor(dateKey(DateTime.now())),
          ]),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox.shrink();
            final collection = snapshot.data![0];
            final distribution = snapshot.data![1];
            return Row(
              children: [
                Expanded(
                  child: MilkBuddyStatCard(
                    label: 'Today collected',
                    value: '${_money(collection['litres'])} L',
                    color: MilkBuddyColors.collection,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MilkBuddyStatCard(
                    label: 'Today distributed',
                    value: '${_money(distribution['litres'])} L',
                    color: MilkBuddyColors.distribution,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    ),
  );

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}

class DistributionHome extends StatelessWidget {
  const DistributionHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Distribution')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        HomeAction(
          label: 'Customer Entry',
          icon: Icons.water_drop,
          color: MilkBuddyColors.distribution,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CustomerEntryPage()),
          ),
        ),
        HomeAction(
          label: 'Customer Details',
          icon: Icons.table_view,
          color: MilkBuddyColors.distribution,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CustomerDetailsPage()),
          ),
        ),
        HomeAction(
          label: 'Add Customer',
          icon: Icons.person_add,
          color: MilkBuddyColors.distribution,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddCustomerPage()),
          ),
        ),
        HomeAction(
          label: 'Payment Details',
          icon: Icons.payments,
          color: MilkBuddyColors.distribution,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PaymentDetailsPage()),
          ),
        ),
        HomeAction(
          label: 'Distribution Reports',
          icon: Icons.bar_chart,
          color: MilkBuddyColors.distribution,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DistributionReportsPage()),
          ),
        ),
      ],
    ),
  );
}

class DistributionReportsPage extends StatefulWidget {
  const DistributionReportsPage({super.key});
  @override
  State<DistributionReportsPage> createState() =>
      _DistributionReportsPageState();
}

class _DistributionReportsPageState extends State<DistributionReportsPage> {
  late DateTime startDate;
  late DateTime endDate;
  late Future<Map<String, Object?>> report;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    startDate = DateTime(today.year, today.month, today.day);
    endDate = startDate;
    _reload();
  }

  void _reload() {
    report = AppDatabase.instance.distributionReportForRange(
      dateKey(startDate),
      dateKey(endDate),
    );
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: startDate, end: endDate),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      startDate = picked.start;
      endDate = picked.end;
      _reload();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
    future: report,
    builder: (context, snapshot) => Scaffold(
      appBar: AppBar(title: const Text('Distribution Reports')),
      body: !snapshot.hasData
          ? const Center(child: CircularProgressIndicator())
          : _body(snapshot.data!),
    ),
  );

  Widget _body(Map<String, Object?> value) {
    final totals = value['totals']! as Map<String, Object?>;
    final rows = value['rows']! as List<Map<String, Object?>>;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          onPressed: _pickRange,
          icon: const Icon(Icons.calendar_month),
          label: Text(
            '${_friendlyDate(startDate)} - ${_friendlyDate(endDate)}',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: MilkBuddyColors.distribution,
            side: const BorderSide(color: MilkBuddyColors.distributionBorder),
            alignment: Alignment.centerLeft,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MilkBuddyStatCard(
                label: 'Customers',
                value: '${(totals['customers'] as num?)?.toInt() ?? 0}',
                color: MilkBuddyColors.distribution,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MilkBuddyStatCard(
                label: 'Milk distributed',
                value: '${_money(totals['litres'])} L',
                color: MilkBuddyColors.distribution,
              ),
            ),
          ],
        ),
        MilkBuddyStatCard(
          label: 'Distribution value',
          value: '₹${_money(totals['value'])}',
          color: MilkBuddyColors.distribution,
        ),
        const SizedBox(height: 12),
        Text(
          'Customer breakdown',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const Text('No distribution entries for this date range.')
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Days')),
                DataColumn(label: Text('Milk distributed')),
                DataColumn(label: Text('Value')),
              ],
              rows: rows
                  .map(
                    (row) => DataRow(
                      cells: [
                        DataCell(Text(row['name']! as String)),
                        DataCell(
                          Text('${(row['days'] as num?)?.toInt() ?? 0}'),
                        ),
                        DataCell(Text('${_money(row['litres'])} L')),
                        DataCell(Text('₹${_money(row['value'])}')),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }
}

class HomeAction extends StatelessWidget {
  const HomeAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.color = MilkBuddyColors.primaryText,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            color: MilkBuddyColors.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: color),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class MilkBuddyStatCard extends StatelessWidget {
  const MilkBuddyStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: MilkBuddyColors.secondaryText),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class MilkBuddyStatusBadge extends StatelessWidget {
  const MilkBuddyStatusBadge({
    super.key,
    required this.label,
    required this.value,
    required this.pending,
  });
  final String label;
  final String value;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final color = pending ? MilkBuddyColors.pending : MilkBuddyColors.paid;
    final fill = pending
        ? MilkBuddyColors.pendingFill
        : MilkBuddyColors.paidFill;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class DateRangeFilterBar extends StatelessWidget {
  const DateRangeFilterBar({
    super.key,
    required this.startDate,
    required this.endDate,
    required this.onRangeSelected,
    required this.onClear,
    required this.color,
  });

  final DateTime? startDate;
  final DateTime? endDate;
  final void Function(DateTime start, DateTime end) onRangeSelected;
  final VoidCallback onClear;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hasFilter = startDate != null && endDate != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  initialDateRange: hasFilter
                      ? DateTimeRange(start: startDate!, end: endDate!)
                      : null,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  onRangeSelected(picked.start, picked.end);
                }
              },
              icon: const Icon(Icons.calendar_month),
              label: Text(
                hasFilter
                    ? '${_friendlyDate(startDate!)} - ${_friendlyDate(endDate!)}'
                    : 'Filter by date',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color.withOpacity(0.5)),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(16),
              ),
            ),
          ),
          if (hasFilter) ...[
            const SizedBox(width: 8),
            IconButton(
              onPressed: onClear,
              icon: const Icon(Icons.clear),
              tooltip: 'Clear filter',
              color: color,
            ),
          ],
        ],
      ),
    );
  }
}

class BillingCycleSelector extends StatelessWidget {
  const BillingCycleSelector({
    super.key,
    required this.cycle,
    required this.onPrevious,
    required this.onNext,
    required this.color,
    this.isPaid = false,
  });

  final BillingCycle? cycle;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final Color color;
  final bool isPaid;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Previous cycle',
            color: color,
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isPaid) ...[
                    Icon(Icons.check_circle, color: color, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      cycle == null ? 'No billing cycle' : _cycleLabel(cycle!),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Next cycle',
            color: color,
          ),
        ],
      ),
    );
  }
}

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  GoogleSignInAccount? _account;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _restoreSignIn();
  }

  Future<void> _restoreSignIn() async {
    try {
      _account = await BackupService.instance.restorePreviousSignIn();
    } catch (_) {
      _account = null;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      final account = await BackupService.instance.signIn();
      if (mounted) setState(() => _account = account);
    } catch (error) {
      if (mounted) _message(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    await BackupService.instance.signOut();
    if (mounted) setState(() => _account = null);
  }

  Future<void> _backup() async {
    if (_account == null) return;
    setState(() => _busy = true);
    try {
      await BackupService.instance.uploadBackup(_account!);
      if (mounted) _message('Backup uploaded successfully.');
    } catch (error) {
      if (mounted) _message('Backup failed: ${_errorMessage(error)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    if (_account == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text(
          'This will merge your Google Drive backup with the data currently '
          'stored on this device. Existing local data will be kept. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await BackupService.instance.restoreFromDrive(_account!);
      if (mounted) _message('Backup restored successfully.');
    } catch (error) {
      if (mounted) {
        _message('Restore failed: ${_errorMessage(error)}');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is UnsupportedError) {
      return error.message?.toString() ?? error.toString();
    }
    if (error is StateError) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Google Backup')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 16),
        if (_account == null) ...[
          const Text('Sign in to back up or restore your offline data.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _signIn,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.account_circle),
            label: const Text('Sign in with Google'),
          ),
        ] else ...[
          Text('Signed in as ${_account!.email}'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _backup,
            icon: const Icon(Icons.cloud_upload),
            label: const Text('Backup Now'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _restore,
            icon: const Icon(Icons.cloud_download),
            label: const Text('Restore from Backup'),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _busy ? null : _signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ],
    ),
  );
}

bool rowHasDatabaseEntry(Map<String, Object?> row) => row['entry_id'] != null;

class CustomerEntryPage extends StatefulWidget {
  const CustomerEntryPage({super.key});
  @override
  State<CustomerEntryPage> createState() => _CustomerEntryPageState();
}

class _CustomerEntryPageState extends State<CustomerEntryPage> {
  DateTime _entryDate = DateTime.now();
  late Future<List<Map<String, Object?>>> _rows;
  final Map<int, double?> _morning = {};
  final Map<int, double?> _evening = {};
  final Set<int> _touchedMorning = <int>{};
  final Set<int> _touchedEvening = <int>{};
  final TextEditingController _search = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    _morning.clear();
    _evening.clear();
    _touchedMorning.clear();
    _touchedEvening.clear();
    _rows = AppDatabase.instance.customerEntryRows(dateKey(_entryDate));
  }

  Future<void> _changeDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _entryDate = picked;
      _reload();
    });
  }

  Future<void> _saveAll() async {
    final rows = await _rows;
    for (final row in rows) {
      final id = row['id']! as int;
      final shifts = row['shifts']! as String;
      final hadEntry = row['entry_id'] != null;
      final touchedM = _touchedMorning.contains(id);
      final touchedE = _touchedEvening.contains(id);
      // Skip customers that had no prior entry and weren't touched this session.
      if (!hadEntry && !touchedM && !touchedE) continue;
      await AppDatabase.instance.saveEntry(
        customerId: id,
        date: dateKey(_entryDate),
        morningQty: shifts == 'evening' ? null : _morning[id],
        eveningQty: shifts == 'morning' ? null : _evening[id],
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('All customer entries saved')));
    setState(() {
      _morning.clear();
      _evening.clear();
      _touchedMorning.clear();
      _touchedEvening.clear();
      _reload();
    });
  }

  void _setInitialValues(List<Map<String, Object?>> rows) {
    for (final row in rows) {
      final id = row['id']! as int;
      // If an entry already exists for this date, seed from saved values.
      // Otherwise leave the map empty (null) so no chip is preselected.
      // The row's border color is driven by `entry_id != null` from the query.
      if (row['entry_id'] != null) {
        _morning.putIfAbsent(
          id,
          () => (row['entry_morning_qty'] as num?)?.toDouble(),
        );
        _evening.putIfAbsent(
          id,
          () => (row['entry_evening_qty'] as num?)?.toDouble(),
        );
      }
      // No else clause — leave unsaved customers out of the map entirely
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: _rows,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const [];
          if (snapshot.hasData) _setInitialValues(rows);
          final visibleRows = _searchQuery.isEmpty
              ? rows
              : rows
                    .where(
                      (r) => (r['name']! as String)
                          .toLowerCase()
                          .contains(_searchQuery),
                    )
                    .toList();
          return Scaffold(
            appBar: AppBar(
              title: const Text('Customer Entry'),
              actions: [
                IconButton(
                  tooltip: 'Summary table',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CustomerSummaryPage(),
                    ),
                  ),
                  icon: const Icon(Icons.table_view),
                ),
              ],
            ),
            body: snapshot.connectionState != ConnectionState.done
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? _EmptyState(onAdd: () => _openAddCustomer(context))
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _changeDate,
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(
                                dateKey(_entryDate) == dateKey(DateTime.now())
                                    ? 'Today'
                                    : _friendlyDate(_entryDate),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: MilkBuddyColors.distribution,
                                side: const BorderSide(
                                  color: MilkBuddyColors.distributionBorder,
                                ),
                              ),
                            ),
                            const Spacer(),
                            const Text('Tap a quantity'),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(
                            () => _searchQuery = v.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search by name',
                            isDense: true,
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: _searchQuery.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: visibleRows.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text('No customers match the search.'),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  4,
                                  12,
                                  16,
                                ),
                                itemCount: visibleRows.length,
                                separatorBuilder: (_, index) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, index) => _BatchCustomerRow(
                                  row: visibleRows[index],
                                  morning: _morning,
                                  evening: _evening,
                                  onMorningChanged: () => setState(() {
                                    _touchedMorning.add(
                                      visibleRows[index]['id']! as int,
                                    );
                                  }),
                                  onEveningChanged: () => setState(() {
                                    _touchedEvening.add(
                                      visibleRows[index]['id']! as int,
                                    );
                                  }),
                                  onChanged: () => setState(() {}),
                                ),
                              ),
                      ),
                    ],
                  ),
            bottomNavigationBar: rows.isEmpty
                ? null
                : SafeArea(
                    minimum: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MilkBuddyColors.distribution,
                      ),
                      onPressed: _saveAll,
                      icon: const Icon(Icons.save),
                      label: const Text('Save All'),
                    ),
                  ),
          );
        },
      );

  void _openAddCustomer(BuildContext context) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AddCustomerPage()));
    if (mounted) {
      setState(_reload);
    }
  }
}

class _BatchCustomerRow extends StatelessWidget {
  const _BatchCustomerRow({
    required this.row,
    required this.morning,
    required this.evening,
    required this.onMorningChanged,
    required this.onEveningChanged,
    required this.onChanged,
  });
  final Map<String, Object?> row;
  final Map<int, double?> morning;
  final Map<int, double?> evening;
  final VoidCallback onMorningChanged;
  final VoidCallback onEveningChanged;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final id = row['id']! as int;
    final shifts = row['shifts']! as String;
    final saved = rowHasDatabaseEntry(row);

    // Check if specific shifts are saved (have a database entry with non-null qty)
    final morningIsSaved = saved && row['entry_morning_qty'] != null;
    final eveningIsSaved = saved && row['entry_evening_qty'] != null;

    final borderColor = saved
        ? const Color(0xff2e7d32) // green for saved today
        : const Color(0xffe0a400); // amber/yellow for not saved yet
    final fill = saved
        ? const Color(0xffeaf3de) // soft green wash (reuse paidFill)
        : const Color(0xfffaf0d8); // soft amber wash
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 82,
              child: Text(
                row['name']! as String,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 6),
            if (shifts != 'evening')
              Expanded(
                child: morningIsSaved
                    ? _SavedQuantityChip(
                        label: 'M',
                        value: morning[id]!,
                        accent: MilkBuddyColors.distribution,
                        onEdit: () {
                          // Re-enable editing by clearing the saved state in UI
                          // User will need to tap a chip to set a new value
                          morning[id] = null;
                          onMorningChanged();
                          onChanged();
                        },
                      )
                    : QuantityChips(
                        label: 'M',
                        value: morning[id],
                        accent: MilkBuddyColors.distribution,
                        onSelected: (value) {
                          morning[id] = value;
                          onMorningChanged();
                          onChanged();
                        },
                      ),
              ),
            if (shifts == 'both') const SizedBox(width: 4),
            if (shifts != 'morning')
              Expanded(
                child: eveningIsSaved
                    ? _SavedQuantityChip(
                        label: 'E',
                        value: evening[id]!,
                        accent: MilkBuddyColors.distribution,
                        onEdit: () {
                          // Re-enable editing
                          evening[id] = null;
                          onEveningChanged();
                          onChanged();
                        },
                      )
                    : QuantityChips(
                        label: 'E',
                        value: evening[id],
                        accent: MilkBuddyColors.distribution,
                        onSelected: (value) {
                          evening[id] = value;
                          onEveningChanged();
                          onChanged();
                        },
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact display for a saved shift value: just shows the quantity + edit icon
class _SavedQuantityChip extends StatelessWidget {
  const _SavedQuantityChip({
    required this.label,
    required this.value,
    required this.onEdit,
    required this.accent,
  });
  final String label;
  final double value;
  final VoidCallback onEdit;
  final Color accent;

  String _quantity(double? v) =>
      v == null ? '' : (v % 1 == 0 ? v.toInt().toString() : v.toString());

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          InkWell(
            onTap: onEdit,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _quantity(value),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.edit, size: 16, color: accent),
                ],
              ),
            ),
          ),
        ],
      );
}

class QuantityChips extends StatelessWidget {
  const QuantityChips({
    required this.label,
    required this.value,
    required this.onSelected,
    this.accent = MilkBuddyColors.distribution,
  });
  final String label;
  final double? value;
  final ValueChanged<double?> onSelected;
  final Color accent;

  bool get _isCustomValue =>
      value != null && value != 0 && ![1.0, 1.5, 2.0].contains(value);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall),
      Wrap(
        spacing: 3,
        runSpacing: 3,
        children: [
          for (final quantity in [1.0, 1.5, 2.0])
            _quantityChip(context, quantity, _quantity(quantity)),
          _quantityChip(context, value ?? 0, 'Custom', custom: true),
        ],
      ),
    ],
  );

  Widget _quantityChip(
    BuildContext context,
    double quantity,
    String label, {
    bool custom = false,
  }) {
    final selected = custom
        ? _isCustomValue
        : value == quantity;
    return ChoiceChip(
      label: custom
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Text(
                    _quantity(value),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 4),
                ],
                const Icon(Icons.edit, size: 16),
              ],
            )
          : Text(label),
      selected: selected,
      selectedColor: accent == MilkBuddyColors.collection
          ? MilkBuddyColors.collectionFill
          : MilkBuddyColors.distributionFill,
      side: BorderSide(
        color: selected ? accent : MilkBuddyColors.border,
        width: selected ? 1.5 : 1,
      ),
      labelStyle: TextStyle(
        color: selected ? accent : MilkBuddyColors.primaryText,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      showCheckmark: !custom,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      onSelected: (_) async {
        if (!custom) {
          onSelected(selected ? null : quantity);
          return;
        }
        final controller = TextEditingController(
          text: value == null || value == 0 ? '' : _quantity(value),
        );
        final customValue = await showDialog<double>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('$label quantity (L)'),
            content: TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(context, double.tryParse(controller.text)),
                child: const Text('Use'),
              ),
            ],
          ),
        );
        // Don't dispose controller here — it's local and will be GC'd.
        // Disposing while the dialog's widget tree still holds a reference
        // causes a '_dependents.isEmpty' assertion failure.
        if (customValue != null) onSelected(customValue);
      },
    );
  }
}

class CustomerEntryFormPage extends StatefulWidget {
  const CustomerEntryFormPage({super.key, required this.customer});
  final Map<String, Object?> customer;

  @override
  State<CustomerEntryFormPage> createState() => _CustomerEntryFormPageState();
}

class _CustomerEntryFormPageState extends State<CustomerEntryFormPage> {
  late final TextEditingController _date;
  late final TextEditingController _morning;
  late final TextEditingController _evening;
  late DateTime _entryDate;

  @override
  void initState() {
    super.initState();
    _entryDate = DateTime.now();
    _date = TextEditingController(text: _friendlyDate(_entryDate));
    _morning = TextEditingController(
      text: _quantity(widget.customer['default_qty_morning']),
    );
    _evening = TextEditingController(
      text: _quantity(widget.customer['default_qty_evening']),
    );
  }

  @override
  void dispose() {
    _date.dispose();
    _morning.dispose();
    _evening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final shifts = widget.customer['shifts']! as String;
    await AppDatabase.instance.saveEntry(
      customerId: widget.customer['id']! as int,
      date: dateKey(_entryDate),
      morningQty: shifts == 'evening' ? null : double.tryParse(_morning.text),
      eveningQty: shifts == 'morning' ? null : double.tryParse(_evening.text),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickEntryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select entry date',
    );
    if (picked == null) return;
    setState(() {
      _entryDate = picked;
      _date.text = _friendlyDate(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final shifts = widget.customer['shifts']! as String;
    return Scaffold(
      appBar: AppBar(title: Text(widget.customer['name']! as String)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _date,
            readOnly: true,
            onTap: _pickEntryDate,
            decoration: const InputDecoration(
              labelText: 'Date',
              suffixIcon: const Icon(
                Icons.calendar_month,
                color: MilkBuddyColors.distribution,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (shifts != 'evening') ...[
            TextField(
              controller: _morning,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Morning (L)'),
            ),
            const SizedBox(height: 12),
          ],
          if (shifts != 'morning')
            TextField(
              controller: _evening,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Evening (L)'),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('Save entry'),
          ),
        ],
      ),
    );
  }
}

class CustomerDetailsPage extends StatefulWidget {
  const CustomerDetailsPage({super.key});

  @override
  State<CustomerDetailsPage> createState() => _CustomerDetailsPageState();
}

class _CustomerDetailsPageState extends State<CustomerDetailsPage> {
  late Future<List<Map<String, Object?>>> _customers;
  final TextEditingController _search = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => _customers = AppDatabase.instance.activeCustomers();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Customer Details')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _customers,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final customers = snapshot.data!;
        if (customers.isEmpty) return const _EmptyState();
        final visibleCustomers = _searchQuery.isEmpty
            ? customers
            : customers
                  .where(
                    (c) => (c['name']! as String)
                        .toLowerCase()
                        .contains(_searchQuery),
                  )
                  .toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(
                  () => _searchQuery = v.trim().toLowerCase(),
                ),
                decoration: InputDecoration(
                  hintText: 'Search by name',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _search.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                ),
              ),
            ),
            Expanded(
              child: visibleCustomers.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('No customers match the search.'),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: visibleCustomers.length,
                      separatorBuilder: (_, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final customer = visibleCustomers[index];
                        return ListTile(
                          tileColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          title: Text(customer['name']! as String),
                          subtitle: Text(
                            customer['phone'] as String? ?? 'No phone number',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomerDetailPage(customer: customer),
                              ),
                            );
                            if (mounted) setState(_reload);
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    ),
  );
}

class EditCustomerPage extends StatefulWidget {
  const EditCustomerPage({super.key, required this.customer});
  final Map<String, Object?> customer;

  @override
  State<EditCustomerPage> createState() => _EditCustomerPageState();
}

class _EditCustomerPageState extends State<EditCustomerPage> {
  late final TextEditingController name;
  late final TextEditingController phone;
  late final TextEditingController address;
  late final TextEditingController morning;
  late final TextEditingController evening;
  late final TextEditingController rate;
  late final TextEditingController start;
  late final TextEditingController end;
  late DateTime startDate;
  late DateTime endDate;
  late String shifts;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final startDay = (widget.customer['billing_start_day'] as int?) ?? 1;
    final endDay = (widget.customer['billing_end_day'] as int?) ?? 31;
    startDate = clampDate(today.year, today.month, startDay);
    endDate = clampDate(today.year, today.month, endDay);
    name = TextEditingController(
      text: widget.customer['name'] as String? ?? '',
    );
    phone = TextEditingController(
      text: widget.customer['phone'] as String? ?? '',
    );
    address = TextEditingController(
      text: widget.customer['address'] as String? ?? '',
    );
    morning = TextEditingController(
      text: _quantity(widget.customer['default_qty_morning']),
    );
    evening = TextEditingController(
      text: _quantity(widget.customer['default_qty_evening']),
    );
    rate = TextEditingController(text: _money(widget.customer['current_rate']));
    start = TextEditingController(text: _friendlyDate(startDate));
    end = TextEditingController(text: _friendlyDate(endDate));
    shifts = widget.customer['shifts']! as String;
  }

  @override
  void dispose() {
    for (final controller in [
      name,
      phone,
      address,
      morning,
      evening,
      rate,
      start,
      end,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? startDate : endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        startDate = picked;
        start.text = _friendlyDate(picked);
      } else {
        endDate = picked;
        end.text = _friendlyDate(picked);
      }
    });
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty || double.tryParse(rate.text) == null) return;
    await AppDatabase.instance.updateCustomer(
      customerId: widget.customer['id']! as int,
      name: name.text,
      phone: phone.text,
      address: address.text,
      shifts: shifts,
      morningQuantity: double.tryParse(morning.text) ?? 0,
      eveningQuantity: double.tryParse(evening.text) ?? 0,
      rate: double.parse(rate.text),
      billingStart: startDate.day,
      billingEnd: endDate.day,
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit customer')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Name *'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: address,
          decoration: const InputDecoration(labelText: 'Address'),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: shifts,
          decoration: const InputDecoration(labelText: 'Shifts'),
          items: const [
            DropdownMenuItem(value: 'morning', child: Text('Morning only')),
            DropdownMenuItem(value: 'evening', child: Text('Evening only')),
            DropdownMenuItem(value: 'both', child: Text('Morning and evening')),
          ],
          onChanged: (value) => setState(() => shifts = value!),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: morning,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Morning default (L)',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: evening,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Evening default (L)',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Rate per litre',
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: start,
                readOnly: true,
                onTap: () => _pickDate(isStart: true),
                decoration: const InputDecoration(
                  labelText: 'Billing start date',
                  suffixIcon: const Icon(
                    Icons.calendar_month,
                    color: MilkBuddyColors.distribution,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: end,
                readOnly: true,
                onTap: () => _pickDate(isStart: false),
                decoration: const InputDecoration(
                  labelText: 'Billing end date',
                  suffixIcon: const Icon(
                    Icons.calendar_month,
                    color: MilkBuddyColors.distribution,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('Save changes'),
        ),
      ],
    ),
  );
}

class CustomerSummaryPage extends StatelessWidget {
  const CustomerSummaryPage({super.key});

  Future<List<_CustomerSummary>> _load() async {
    final result = <_CustomerSummary>[];
    for (final customer in await AppDatabase.instance.activeCustomers()) {
      final id = customer['id']! as int;
      final cycle = await AppDatabase.instance.cycleContaining(
        id,
        DateTime.now(),
      );
      final status = cycle == null
          ? <String, num>{}
          : await AppDatabase.instance.cycleStatus(id, cycle);
      result.add(
        _CustomerSummary(customer: customer, cycle: cycle, status: status),
      );
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Customer Summary')),
    body: FutureBuilder<List<_CustomerSummary>>(
      future: _load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data!;
        if (rows.isEmpty) return const _EmptyState();
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Name')),
              DataColumn(label: Text('Phone Number')),
              DataColumn(label: Text('Billing Start Date')),
              DataColumn(label: Text('Billing End Date')),
              DataColumn(label: Text('Total Days')),
              DataColumn(label: Text('Total Litres')),
              DataColumn(label: Text('Paid')),
              DataColumn(label: Text('Pending')),
            ],
            rows: rows
                .map(
                  (row) => DataRow(
                    cells: [
                      DataCell(Text(row.customer['name']! as String)),
                      DataCell(Text(row.customer['phone'] as String? ?? '')),
                      DataCell(
                        Text(
                          row.cycle == null
                              ? '-'
                              : _friendlyDate(row.cycle!.start),
                        ),
                      ),
                      DataCell(
                        Text(
                          row.cycle == null
                              ? '-'
                              : _friendlyDate(row.cycle!.end),
                        ),
                      ),
                      DataCell(Text('${row.status['days']?.toInt() ?? 0}')),
                      DataCell(Text('${_money(row.status['litres'])} L')),
                      DataCell(Text('₹${_money(row.status['paid'])}')),
                      DataCell(Text('₹${_money(row.status['remaining'])}')),
                    ],
                  ),
                )
                .toList(),
          ),
        );
      },
    ),
  );
}

class _CustomerSummary {
  const _CustomerSummary({
    required this.customer,
    required this.cycle,
    required this.status,
  });
  final Map<String, Object?> customer;
  final BillingCycle? cycle;
  final Map<String, num> status;
}

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.onChanged});
  final VoidCallback onChanged;
  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  late Future<List<Map<String, Object?>>> customers;
  @override
  void initState() {
    super.initState();
    customers = AppDatabase.instance.activeCustomers();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Customers')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.person_add),
      label: const Text('Add customer'),
    ),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: customers,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.isEmpty) return _EmptyState(onAdd: _add);
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.length,
          separatorBuilder: (_, index) => const SizedBox(height: 8),
          itemBuilder: (_, index) {
            final customer = snapshot.data![index];
            return ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(customer['name']! as String),
              subtitle: Text(
                '${customer['shifts']}  •  ₹${_money(customer['current_rate'])}/L',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CustomerDetailPage(customer: customer),
                ),
              ),
            );
          },
        );
      },
    ),
  );

  Future<void> _add() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AddCustomerPage()));
    if (mounted) {
      setState(() => customers = AppDatabase.instance.activeCustomers());
    }
    widget.onChanged();
  }
}

class AddCustomerPage extends StatefulWidget {
  const AddCustomerPage({super.key});
  @override
  State<AddCustomerPage> createState() => _AddCustomerPageState();
}

class _AddCustomerPageState extends State<AddCustomerPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final morning = TextEditingController(text: '0');
  final evening = TextEditingController(text: '0');
  final rate = TextEditingController();
  late final TextEditingController start;
  late final TextEditingController end;
  late DateTime startDate;
  late DateTime endDate;
  String shifts = 'both';

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    startDate = DateTime(today.year, today.month, 1);
    endDate = DateTime(today.year, today.month + 1, 0);
    start = TextEditingController(text: _friendlyDate(startDate));
    end = TextEditingController(text: _friendlyDate(endDate));
  }

  @override
  void dispose() {
    for (final controller in [
      name,
      phone,
      address,
      morning,
      evening,
      rate,
      start,
      end,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty || double.tryParse(rate.text) == null) return;
    await AppDatabase.instance.saveCustomer(
      name: name.text,
      phone: phone.text,
      address: address.text,
      shifts: shifts,
      morningQuantity: double.tryParse(morning.text) ?? 0,
      eveningQuantity: double.tryParse(evening.text) ?? 0,
      rate: double.parse(rate.text),
      billingStart: startDate.day,
      billingEnd: endDate.day,
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickBillingDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? startDate : endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: isStart
          ? 'Select billing start date'
          : 'Select billing end date',
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        startDate = picked;
        start.text = _friendlyDate(picked);
      } else {
        endDate = picked;
        end.text = _friendlyDate(picked);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add customer')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Name *'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone (optional)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: address,
          decoration: const InputDecoration(labelText: 'Address (optional)'),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: shifts,
          decoration: const InputDecoration(labelText: 'Shifts'),
          items: const [
            DropdownMenuItem(value: 'morning', child: Text('Morning only')),
            DropdownMenuItem(value: 'evening', child: Text('Evening only')),
            DropdownMenuItem(value: 'both', child: Text('Morning and evening')),
          ],
          onChanged: (value) => setState(() => shifts = value!),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: morning,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Morning default (L)',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: evening,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Evening default (L)',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Rate per litre *',
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: start,
                readOnly: true,
                onTap: () => _pickBillingDate(isStart: true),
                decoration: const InputDecoration(
                  labelText: 'Billing start date',
                  suffixIcon: const Icon(
                    Icons.calendar_month,
                    color: MilkBuddyColors.distribution,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: end,
                readOnly: true,
                onTap: () => _pickBillingDate(isStart: false),
                decoration: const InputDecoration(
                  labelText: 'Billing end date',
                  suffixIcon: Icon(Icons.calendar_month),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('Save customer'),
        ),
      ],
    ),
  );
}

class PaymentDetailsPage extends StatefulWidget {
  const PaymentDetailsPage({super.key});
  @override
  State<PaymentDetailsPage> createState() => _PaymentDetailsPageState();
}

class _PaymentDetailsPageState extends State<PaymentDetailsPage> {
  late Future<List<Map<String, Object?>>> _customers;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _customers = AppDatabase.instance.activeCustomers();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment details')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _customers,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final customers = snapshot.data!;
        if (customers.isEmpty) return const _EmptyState();
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: customers.length,
          separatorBuilder: (_, index) => const SizedBox(height: 8),
          itemBuilder: (_, index) {
            final customer = customers[index];
            return ListTile(
              tileColor: Colors.white,
              title: Text(customer['name']! as String),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PaymentCustomerPage(customer: customer),
                  ),
                );
                if (mounted) setState(_reload);
              },
            );
          },
        );
      },
    ),
  );
}

class PaymentCustomerPage extends StatefulWidget {
  const PaymentCustomerPage({super.key, required this.customer});
  final Map<String, Object?> customer;

  @override
  State<PaymentCustomerPage> createState() => _PaymentCustomerPageState();
}

class _PaymentCustomerPageState extends State<PaymentCustomerPage> {
  late Future<List<Map<String, Object?>>> _payments;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _payments = AppDatabase.instance.paymentHistory(
    widget.customer['id']! as int,
  );

  void _refreshList() {
    if (!mounted) return;
    setState(_reload);
  }

  Future<void> _showQuickPaymentDialog() async {
    final pending = await AppDatabase.instance.pendingCycles(
      widget.customer['id']! as int,
    );
    if (!mounted) return;

    // Get all cycles (pending + current)
    final cycles = pending.map((item) => item['cycle']! as BillingCycle).toList();
    if (cycles.isEmpty) {
      final current = await AppDatabase.instance.cycleContaining(
        widget.customer['id']! as int,
        DateTime.now(),
      );
      if (current != null) cycles.add(current);
    }

    if (cycles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No customer billing cycles are available.'),
        ),
      );
      return;
    }

    final remaining = pending.fold<num>(
      0,
      (total, item) => total + (item['remaining']! as num),
    );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => _QuickPaymentDialog(
        title: 'Payment from customer',
        remaining: remaining,
        cycles: cycles,
        defaultCycle: cycles.first,
      ),
    );

    if (!mounted) return;
    if (result != null && result['amount'] != null && result['amount'] > 0) {
      await AppDatabase.instance.recordPayment(
        customerId: widget.customer['id']! as int,
        amount: result['amount'],
        date: DateTime.now(),
        startingCycle: result['cycle'],
      );
      _refreshList();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.customer['name']! as String)),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _payments,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          HomeAction(
            label: 'Update Payment',
            icon: Icons.edit,
            color: MilkBuddyColors.distribution,
            onTap: _showQuickPaymentDialog,
          ),
          HomeAction(
            label: 'Remaining Payment',
            icon: Icons.account_balance_wallet,
            color: MilkBuddyColors.distribution,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => RemainingPaymentPage(customer: widget.customer),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Payment history',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (!snapshot.hasData)
            const Center(child: CircularProgressIndicator())
          else if (snapshot.data!.isEmpty)
            const _EmptyHistory()
          else
            ...snapshot.data!.map(
              (payment) => Card(
                child: ListTile(
                  title: Row(
                    children: [
                      MilkBuddyStatusBadge(
                        label: 'Paid',
                        value: '₹${_money(payment['amount_allocated'])}',
                        pending: false,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${payment['payment_date']}')),
                    ],
                  ),
                  subtitle: Text(
                    'for ${payment['billing_period_start']} to ${payment['billing_period_end']}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit payment',
                        icon: const Icon(Icons.edit),
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PaymentFormPage(
                                customer: widget.customer,
                                payment: payment,
                              ),
                            ),
                          );
                          if (mounted) setState(_reload);
                        },
                      ),
                      IconButton(
                        tooltip: 'Delete payment',
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deletePayment(payment),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Future<void> _deletePayment(Map<String, Object?> payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete payment?'),
        content: Text(
          'Delete this payment of ₹${_money(payment['payment_amount'])} for '
          '${payment['billing_period_start']} to ${payment['billing_period_end']}? '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AppDatabase.instance.deletePayment(payment['id']! as int);
    _refreshList();
  }
}

class _QuickPaymentDialog extends StatefulWidget {
  const _QuickPaymentDialog({
    required this.title,
    required this.remaining,
    required this.cycles,
    required this.defaultCycle,
  });

  final String title;
  final num remaining;
  final List<BillingCycle> cycles;
  final BillingCycle defaultCycle;

  @override
  State<_QuickPaymentDialog> createState() => _QuickPaymentDialogState();
}

class _QuickPaymentDialogState extends State<_QuickPaymentDialog> {
  late final TextEditingController amount;
  late BillingCycle selectedCycle;

  @override
  void initState() {
    super.initState();
    amount = TextEditingController();
    selectedCycle = widget.defaultCycle;
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Remaining payment: ₹${_money(widget.remaining)}'),
          const SizedBox(height: 16),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Amount',
              prefixText: '₹ ',
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: '${dateKey(selectedCycle.start)}|${dateKey(selectedCycle.end)}',
            decoration: const InputDecoration(
              labelText: 'Paying for cycle',
            ),
            items: widget.cycles.map((cycle) {
              final key = '${dateKey(cycle.start)}|${dateKey(cycle.end)}';
              return DropdownMenuItem(
                value: key,
                child: Text(_cycleLabel(cycle)),
              );
            }).toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                selectedCycle = widget.cycles.firstWhere(
                  (cycle) => '${dateKey(cycle.start)}|${dateKey(cycle.end)}' == value,
                );
              });
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = double.tryParse(amount.text);
            if (value != null && value > 0) {
              Navigator.pop(context, {
                'amount': value,
                'cycle': selectedCycle,
              });
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class PaymentFormPage extends StatefulWidget {
  const PaymentFormPage({super.key, required this.customer, this.payment});
  final Map<String, Object?> customer;
  final Map<String, Object?>? payment;
  @override
  State<PaymentFormPage> createState() => _PaymentFormPageState();
}

class _PaymentFormPageState extends State<PaymentFormPage> {
  late final TextEditingController amount;
  late Future<List<BillingCycle>> _cycles;
  late Future<num> _remainingBalance;
  BillingCycle? selectedCycle;
  late DateTime paymentDate;

  @override
  void initState() {
    super.initState();
    paymentDate = widget.payment == null
        ? DateTime.now()
        : DateTime.parse(widget.payment!['payment_date']! as String);
    amount = TextEditingController(
      text: widget.payment == null
          ? ''
          : _money(widget.payment!['payment_amount']),
    );
    selectedCycle = widget.payment == null
        ? null
        : BillingCycle(
            start: DateTime.parse(
              widget.payment!['billing_period_start']! as String,
            ),
            end: DateTime.parse(
              widget.payment!['billing_period_end']! as String,
            ),
          );
    _cycles = _loadCycles();
    _remainingBalance = _loadRemainingBalance();
  }

  Future<List<BillingCycle>> _loadCycles() async {
    final pending = await AppDatabase.instance.pendingCycles(
      widget.customer['id']! as int,
    );
    final cycles = pending
        .map((item) => item['cycle']! as BillingCycle)
        .toList();
    if (cycles.isEmpty) {
      final current = await AppDatabase.instance.cycleContaining(
        widget.customer['id']! as int,
        paymentDate,
      );
      if (current != null) cycles.add(current);
    }
    if (selectedCycle != null &&
        !cycles.any(
          (cycle) =>
              cycle.start == selectedCycle!.start &&
              cycle.end == selectedCycle!.end,
        )) {
      cycles.insert(0, selectedCycle!);
    }
    if (cycles.isNotEmpty && selectedCycle == null) {
      selectedCycle = cycles.first;
    }
    return cycles;
  }

  Future<num> _loadRemainingBalance() async {
    final pending = await AppDatabase.instance.pendingCycles(
      widget.customer['id']! as int,
    );
    return pending.fold<num>(
      0,
      (total, item) => total + (item['remaining']! as num),
    );
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = double.tryParse(amount.text);
    if (value == null || value <= 0 || selectedCycle == null) return;
    if (widget.payment == null) {
      await AppDatabase.instance.recordPayment(
        customerId: widget.customer['id']! as int,
        amount: value,
        date: paymentDate,
        startingCycle: selectedCycle,
      );
    } else {
      await AppDatabase.instance.updatePayment(
        paymentId: widget.payment!['id']! as int,
        customerId: widget.customer['id']! as int,
        amount: value,
        paymentDate: paymentDate,
        startingCycle: selectedCycle,
      );
    }
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.payment == null ? 'Update payment' : 'Edit payment'),
    ),
    body: FutureBuilder<List<BillingCycle>>(
      future: _cycles,
      builder: (context, snapshot) {
        final cycles = snapshot.data ?? const <BillingCycle>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<num>(
              future: _remainingBalance,
              builder: (context, remainingSnapshot) {
                final totalRemaining = remainingSnapshot.data ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Remaining payment: ₹${_money(totalRemaining)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Payment amount',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 16),
            if (!snapshot.hasData)
              const Center(child: CircularProgressIndicator())
            else if (cycles.isEmpty)
              const Text(
                'No billing cycle configuration is available for this customer.',
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: selectedCycle == null
                    ? null
                    : '${dateKey(selectedCycle!.start)}|${dateKey(selectedCycle!.end)}',
                decoration: const InputDecoration(
                  labelText: 'Apply from billing cycle',
                ),
                items: cycles.map((cycle) {
                  final key = '${dateKey(cycle.start)}|${dateKey(cycle.end)}';
                  return DropdownMenuItem(
                    value: key,
                    child: Text(_cycleLabel(cycle)),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(
                    () => selectedCycle = cycles.firstWhere(
                      (cycle) =>
                          '${dateKey(cycle.start)}|${dateKey(cycle.end)}' ==
                          value,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              const Text(
                'Payments use pending cycles first. If there is no outstanding balance, this is recorded for the current cycle as an advance.',
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.save),
              label: const Text('Submit'),
            ),
          ],
        );
      },
    ),
  );
}

class RemainingPaymentPage extends StatelessWidget {
  const RemainingPaymentPage({super.key, required this.customer});
  final Map<String, Object?> customer;

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, Object?>>>(
    future: AppDatabase.instance.pendingCycles(customer['id']! as int),
    builder: (context, snapshot) {
      final cycles = snapshot.data ?? const [];
      return Scaffold(
        appBar: AppBar(title: const Text('Remaining payment')),
        body: !snapshot.hasData
            ? const Center(child: CircularProgressIndicator())
            : cycles.isEmpty
            ? const _EmptyState(message: 'No remaining payment.')
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: cycles.length,
                itemBuilder: (_, index) {
                  final item = cycles[index];
                  final cycle = item['cycle']! as BillingCycle;
                  return Card(
                    child: ListTile(
                      title: Text(_cycleLabel(cycle)),
                      subtitle: Text(
                        '${_money(item['remaining_litres'])} L  •  ₹${_money(item['remaining'])} remaining',
                      ),
                    ),
                  );
                },
              ),
      );
    },
  );
}

class CustomerDetailPage extends StatefulWidget {
  const CustomerDetailPage({super.key, required this.customer});
  final Map<String, Object?> customer;

  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  late Future<_CustomerDetailData> _data;
  BillingCycle? _selectedCycle;
  DateTime? _filterStart;
  DateTime? _filterEnd;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _data = _load();
    });
  }

  void _setDateRange(DateTime start, DateTime end) {
    setState(() {
      _filterStart = start;
      _filterEnd = end;
      _data = _load();
    });
  }

  void _clearFilter() {
    setState(() {
      _filterStart = null;
      _filterEnd = null;
      _data = _load();
    });
  }

  Future<void> _navigateCycle(int direction) async {
    final customerId = widget.customer['id']! as int;
    final current = _selectedCycle ?? await AppDatabase.instance.cycleContaining(
      customerId,
      DateTime.now(),
    );
    if (current == null) return;

    final reference = direction > 0
        ? nextCycleReference(current)
        : DateTime(current.start.year, current.start.month, current.start.day - 1);

    final newCycle = await AppDatabase.instance.cycleContaining(
      customerId,
      reference,
    );

    if (newCycle != null) {
      setState(() {
        _selectedCycle = newCycle;
        // Clear date filter when changing cycle
        _filterStart = null;
        _filterEnd = null;
        _data = _load();
      });
    }
  }

  Future<void> _editCustomer() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditCustomerPage(customer: widget.customer),
      ),
    );
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _deleteCustomer() async {
    final firstConfirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete customer?'),
        content: Text(
          'Are you sure you want to delete ${widget.customer['name']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (firstConfirmation != true || !mounted) return;
    final secondConfirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm permanent deletion'),
        content: const Text(
          'This removes the customer and all their entries and payments. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (secondConfirmation != true) return;
    
    try {
      await AppDatabase.instance.deleteCustomer(widget.customer['id']! as int);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.customer['name']} deleted successfully')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting customer: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<_CustomerDetailData> _load() async {
    final customerId = widget.customer['id']! as int;

    // Get the current cycle if none selected
    final currentCycle = await AppDatabase.instance.cycleContaining(
      customerId,
      DateTime.now(),
    );

    // Use selected cycle or fall back to current cycle
    final cycle = _selectedCycle ?? currentCycle;

    // Summary is always calculated from the selected billing cycle (not affected by date filter)
    final status = cycle == null
        ? null
        : await AppDatabase.instance.cycleStatus(customerId, cycle);
    final pending = await AppDatabase.instance.totalPendingFor(customerId);

    // Daily history uses date filter if set, otherwise shows all entries in the selected cycle
    final hasFilter = _filterStart != null && _filterEnd != null;
    final history = hasFilter
        ? await AppDatabase.instance.dailyHistoryForRange(
            customerId,
            _filterStart!,
            _filterEnd!,
          )
        : cycle != null
            ? await AppDatabase.instance.dailyHistoryForRange(
                customerId,
                cycle.start,
                cycle.end,
              )
            : await AppDatabase.instance.dailyHistory(customerId);

    return _CustomerDetailData(
      cycle: cycle,
      status: status,
      pending: pending,
      history: history,
    );
  }

  Future<void> _editEntry(Map<String, Object?> entry) async {
    final morning = TextEditingController(
      text: _quantity(entry['morning_qty']),
    );
    final evening = TextEditingController(
      text: _quantity(entry['evening_qty']),
    );
    final values = await showDialog<List<double?>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit ${entry['date']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: morning,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Morning (L)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: evening,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Evening (L)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, [
              double.tryParse(morning.text),
              double.tryParse(evening.text),
            ]),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    morning.dispose();
    evening.dispose();
    if (values == null) return;
    await AppDatabase.instance.updateEntryQuantities(
      entryId: entry['id']! as int,
      morningQty: values[0],
      eveningQty: values[1],
    );
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_CustomerDetailData>(
    future: _data,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final data = snapshot.data!;
      final status = data.status;
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.customer['name']! as String),
          actions: [
            IconButton(
              tooltip: 'Edit customer',
              onPressed: _editCustomer,
              icon: const Icon(Icons.edit),
            ),
            IconButton(
              tooltip: 'Delete customer',
              onPressed: _deleteCustomer,
              icon: const Icon(Icons.delete),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Billing Cycle Selector - controls the financial summary
            BillingCycleSelector(
              cycle: data.cycle,
              onPrevious: () => _navigateCycle(-1),
              onNext: () => _navigateCycle(1),
              color: MilkBuddyColors.distribution,
              isPaid: status != null && status['remaining'] == 0,
            ),
            const SizedBox(height: 16),
            if (status != null)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Total Litres')),
                    DataColumn(label: Text('Total Amount')),
                    DataColumn(label: Text('Paid')),
                    DataColumn(label: Text('Pending')),
                  ],
                  rows: [
                    DataRow(
                      cells: [
                        DataCell(Text('${_money(status['litres'])} L')),
                        DataCell(Text('₹${_money(status['amount'])}')),
                        DataCell(
                          MilkBuddyStatusBadge(
                            label: 'Paid',
                            value: '₹${_money(status['paid'])}',
                            pending: false,
                          ),
                        ),
                        DataCell(
                          MilkBuddyStatusBadge(
                            label: 'Pending',
                            value: '₹${_money(status['remaining'])}',
                            pending: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            Text(
              'Daily history',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            // Date Range Filter - controls ONLY the daily history table
            DateRangeFilterBar(
              startDate: _filterStart,
              endDate: _filterEnd,
              onRangeSelected: (start, end) {
                // Constrain to selected cycle
                if (data.cycle != null) {
                  final constrainedStart = start.isBefore(data.cycle!.start)
                      ? data.cycle!.start
                      : start;
                  final constrainedEnd = end.isAfter(data.cycle!.end)
                      ? data.cycle!.end
                      : end;
                  _setDateRange(constrainedStart, constrainedEnd);
                } else {
                  _setDateRange(start, end);
                }
              },
              onClear: _clearFilter,
              color: MilkBuddyColors.distribution,
            ),
            const SizedBox(height: 8),
            if (data.history.isEmpty)
              const _EmptyHistory()
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('Morning (L)')),
                    DataColumn(label: Text('Evening (L)')),
                    DataColumn(label: Text('Total (L)')),
                    DataColumn(label: Text('Rate')),
                    DataColumn(label: Text('Amount')),
                  ],
                  rows: data.history.map((entry) {
                    final total =
                        ((entry['morning_qty'] as num?) ?? 0) +
                        ((entry['evening_qty'] as num?) ?? 0);
                    return DataRow(
                      onSelectChanged: (_) => _editEntry(entry),
                      cells: [
                        DataCell(Text(entry['date']! as String)),
                        DataCell(Text(_quantity(entry['morning_qty']))),
                        DataCell(Text(_quantity(entry['evening_qty']))),
                        DataCell(Text(_money(total))),
                        DataCell(Text('₹${_money(entry['rate_applied'])}')),
                        DataCell(Text('₹${_money(entry['amount'])}')),
                      ],
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _CustomerDetailData {
  const _CustomerDetailData({
    required this.cycle,
    required this.status,
    required this.pending,
    required this.history,
  });
  final BillingCycle? cycle;
  final Map<String, num>? status;
  final num pending;
  final List<Map<String, Object?>> history;
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: Text('No daily entries yet.')),
  );
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, num>>(
    future: AppDatabase.instance.summaryFor(dateKey(DateTime.now())),
    builder: (context, snapshot) {
      final summary = snapshot.data;
      return Scaffold(
        appBar: AppBar(title: const Text('Reports')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Today', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            _Metric(
              label: 'Customers served',
              value: '${summary?['customers']?.toInt() ?? 0}',
            ),
            _Metric(
              label: 'Milk distributed',
              value: '${_money(summary?['litres'])} L',
            ),
            _Metric(
              label: 'Today\'s value',
              value: '₹${_money(summary?['value'])}',
            ),
          ],
        ),
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(label),
      trailing: Text(
        value,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onAdd, this.message});
  final VoidCallback? onAdd;
  final String? message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.water_drop_outlined,
            size: 52,
            color: Color(0xff147d92),
          ),
          const SizedBox(height: 16),
          Text(
            message ?? 'No customers yet.\nAdd the first customer to start.',
            textAlign: TextAlign.center,
          ),
          if (onAdd != null) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.person_add),
              label: const Text('Add customer'),
            ),
          ],
        ],
      ),
    ),
  );
}

String _quantity(Object? value) => _money(value);
String _money(Object? value) => ((value as num?) ?? 0)
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.00$'), '');
String _friendlyDate(DateTime date) => '${date.day}/${date.month}/${date.year}';
String _cycleLabel(BillingCycle cycle) =>
    '${_friendlyDate(cycle.start)} - ${_friendlyDate(cycle.end)}';
