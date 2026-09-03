import 'package:flutter/material.dart';

import 'billing.dart';
import 'database.dart';
import 'main.dart'
    show
        BillingCycleSelector,
        DateRangeFilterBar,
        MilkBuddyColors,
        MilkBuddyStatCard,
        MilkBuddyStatusBadge,
        QuantityChips;

class CollectionHome extends StatelessWidget {
  const CollectionHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Collection')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _CollectionAction(
          label: 'Supplier Entry',
          icon: Icons.local_drink,
          onTap: () => _open(context, const SupplierEntryPage()),
        ),
        _CollectionAction(
          label: 'Supplier Details',
          icon: Icons.table_view,
          onTap: () => _open(context, const SupplierDetailsPage()),
        ),
        _CollectionAction(
          label: 'Add Supplier',
          icon: Icons.person_add,
          onTap: () => _open(context, const AddSupplierPage()),
        ),
        _CollectionAction(
          label: 'Payment Details',
          icon: Icons.payments,
          onTap: () => _open(context, const SupplierPaymentDetailsPage()),
        ),
        _CollectionAction(
          label: 'Collection Reports',
          icon: Icons.bar_chart,
          onTap: () => _open(context, const CollectionReportsPage()),
        ),
      ],
    ),
  );

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

class _CollectionAction extends StatelessWidget {
  const _CollectionAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              const SizedBox(width: 18),
              Icon(icon, color: MilkBuddyColors.collection, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: MilkBuddyColors.collection,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: MilkBuddyColors.collection,
              ),
              const SizedBox(width: 14),
            ],
          ),
        ),
      ),
    ),
  );
}

class SupplierEntryPage extends StatefulWidget {
  const SupplierEntryPage({super.key});
  @override
  State<SupplierEntryPage> createState() => _SupplierEntryPageState();
}

class _SupplierEntryPageState extends State<SupplierEntryPage> {
  DateTime date = DateTime.now();
  late Future<List<Map<String, Object?>>> rows;
  final morning = <int, double?>{};
  final evening = <int, double?>{};
  final _touchedMorning = <int>{};
  final _touchedEvening = <int>{};
  final TextEditingController _search = TextEditingController();
  String searchQuery = '';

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
    morning.clear();
    evening.clear();
    _touchedMorning.clear();
    _touchedEvening.clear();
    rows = AppDatabase.instance.supplierEntryRows(dateKey(date));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      date = picked;
      _reload();
    });
  }

  void _seed(List<Map<String, Object?>> values) {
    for (final row in values) {
      final id = row['id']! as int;
      // If an entry already exists for this date, seed from saved values.
      // Otherwise leave the map empty (null) so no chip is preselected.
      // The row's border color is driven by `entry_id != null` from the query.
      if (row['entry_id'] != null) {
        morning.putIfAbsent(
          id,
          () => (row['entry_morning_qty'] as num?)?.toDouble(),
        );
        evening.putIfAbsent(
          id,
          () => (row['entry_evening_qty'] as num?)?.toDouble(),
        );
      }
      // No else clause — leave unsaved suppliers out of the map entirely
    }
  }

  Future<void> _save(List<Map<String, Object?>> values) async {
    for (final row in values) {
      final id = row['id']! as int;
      final shifts = row['shifts']! as String;
      final hadEntry = row['entry_id'] != null;
      final touchedM = _touchedMorning.contains(id);
      final touchedE = _touchedEvening.contains(id);
      // Skip rows the user didn't touch AND that have no prior entry today.
      if (!hadEntry && !touchedM && !touchedE) continue;
      await AppDatabase.instance.saveCollectionEntry(
        supplierId: id,
        date: dateKey(date),
        morningQty: shifts == 'evening' ? null : morning[id],
        eveningQty: shifts == 'morning' ? null : evening[id],
      );
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All collection entries saved')),
      );
      setState(() {
        morning.clear();
        evening.clear();
        _touchedMorning.clear();
        _touchedEvening.clear();
        _reload();
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: rows,
        builder: (context, snapshot) {
          final values = snapshot.data ?? const <Map<String, Object?>>[];
          if (snapshot.hasData) _seed(values);
          final visibleValues = searchQuery.isEmpty
              ? values
              : values
                    .where(
                      (r) => (r['name']! as String)
                          .toLowerCase()
                          .contains(searchQuery),
                    )
                    .toList();
          return Scaffold(
            appBar: AppBar(title: const Text('Supplier Entry')),
            body: !snapshot.hasData
                ? const Center(child: CircularProgressIndicator())
                : values.isEmpty
                ? _emptySupplier(context)
                : Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(
                            dateKey(date) == dateKey(DateTime.now())
                                ? 'Today'
                                : _friendly(date),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(
                            () => searchQuery = v.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search by name',
                            isDense: true,
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: searchQuery.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => searchQuery = '');
                                    },
                                  ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: visibleValues.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text('No suppliers match the search.'),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                itemCount: visibleValues.length,
                                separatorBuilder: (_, i) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) => _SupplierRow(
                                  row: visibleValues[i],
                                  morning: morning,
                                  evening: evening,
                                  onMorningChanged: () => setState(() {
                                    _touchedMorning.add(
                                      visibleValues[i]['id']! as int,
                                    );
                                  }),
                                  onEveningChanged: () => setState(() {
                                    _touchedEvening.add(
                                      visibleValues[i]['id']! as int,
                                    );
                                  }),
                                  onChanged: () => setState(() {}),
                                ),
                              ),
                      ),
                    ],
                  ),
            bottomNavigationBar: values.isEmpty
                ? null
                : SafeArea(
                    minimum: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MilkBuddyColors.collection,
                      ),
                      onPressed: () => _save(values),
                      icon: const Icon(Icons.save),
                      label: const Text('Save All'),
                    ),
                  ),
          );
        },
      );

  Widget _emptySupplier(BuildContext context) => const Center(
    child: Text('No active suppliers yet. Add a supplier first.'),
  );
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

class _SupplierRow extends StatelessWidget {
  const _SupplierRow({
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
    final saved = row['entry_id'] != null;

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
              width: 84,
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
                        accent: MilkBuddyColors.collection,
                        onEdit: () {
                          // Re-enable editing by clearing the saved state in UI
                          morning[id] = null;
                          onMorningChanged();
                          onChanged();
                        },
                      )
                    : QuantityChips(
                        label: 'M',
                        value: morning[id],
                        accent: MilkBuddyColors.collection,
                        onSelected: (v) {
                          morning[id] = v;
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
                        accent: MilkBuddyColors.collection,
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
                        accent: MilkBuddyColors.collection,
                        onSelected: (v) {
                          evening[id] = v;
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

class SupplierSummaryPage extends StatelessWidget {
  const SupplierSummaryPage({super.key});

  Future<List<Map<String, Object?>>> _load() async {
    final result = <Map<String, Object?>>[];
    for (final supplier in await AppDatabase.instance.activeSuppliers()) {
      final id = supplier['id']! as int;
      final cycle = await AppDatabase.instance.supplierCycleContaining(
        id,
        DateTime.now(),
      );
      final status = cycle == null
          ? <String, num>{}
          : await AppDatabase.instance.supplierCycleStatus(id, cycle);
      result.add({'supplier': supplier, 'cycle': cycle, 'status': status});
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Collection Summary')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        return SingleChildScrollView(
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
            rows: snapshot.data!.map((item) {
              final supplier = item['supplier']! as Map<String, Object?>;
              final cycle = item['cycle'] as BillingCycle?;
              final status = item['status']! as Map<String, num>;
              return DataRow(
                cells: [
                  DataCell(Text(supplier['name']! as String)),
                  DataCell(Text(supplier['phone'] as String? ?? '')),
                  DataCell(Text(cycle == null ? '-' : _friendly(cycle.start))),
                  DataCell(Text(cycle == null ? '-' : _friendly(cycle.end))),
                  DataCell(Text('${status['days']?.toInt() ?? 0}')),
                  DataCell(Text('${_money(status['litres'])} L')),
                  DataCell(Text('₹${_money(status['paid'])}')),
                  DataCell(Text('₹${_money(status['remaining'])}')),
                ],
              );
            }).toList(),
          ),
        );
      },
    ),
  );
}

class SupplierDetailsPage extends StatefulWidget {
  const SupplierDetailsPage({super.key});
  @override
  State<SupplierDetailsPage> createState() => _SupplierDetailsPageState();
}

class _SupplierDetailsPageState extends State<SupplierDetailsPage> {
  late Future<List<Map<String, Object?>>> suppliers;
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

  void _reload() => suppliers = AppDatabase.instance.activeSuppliers();

  void _refreshList() {
    if (!mounted) return;
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Supplier Details')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: suppliers,
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final values = snapshot.data!;
        if (values.isEmpty)
          return const Center(child: Text('No suppliers yet.'));
        final visibleValues = _searchQuery.isEmpty
            ? values
            : values
                  .where(
                    (s) => (s['name']! as String)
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
              child: visibleValues.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('No suppliers match the search.'),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: visibleValues.length,
                      separatorBuilder: (_, i) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final supplier = visibleValues[i];
                        return ListTile(
                          tileColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          title: Text(supplier['name']! as String),
                          subtitle: Text(
                            supplier['phone'] as String? ?? 'No phone number',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            final changed = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    SupplierDetailPage(supplier: supplier),
                              ),
                            );
                            if (changed == true) _refreshList();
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

class SupplierDetailPage extends StatefulWidget {
  const SupplierDetailPage({super.key, required this.supplier});
  final Map<String, Object?> supplier;
  @override
  State<SupplierDetailPage> createState() => _SupplierDetailPageState();
}

class _SupplierDetailPageState extends State<SupplierDetailPage> {
  late Future<_SupplierDetailData> data;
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
      data = _load();
    });
  }

  void _setDateRange(DateTime start, DateTime end) {
    setState(() {
      _filterStart = start;
      _filterEnd = end;
      data = _load();
    });
  }

  void _clearFilter() {
    setState(() {
      _filterStart = null;
      _filterEnd = null;
      data = _load();
    });
  }

  Future<void> _navigateCycle(int direction) async {
    final supplierId = widget.supplier['id']! as int;
    final current = _selectedCycle ?? await AppDatabase.instance.supplierCycleContaining(
      supplierId,
      DateTime.now(),
    );
    if (current == null) return;

    final reference = direction > 0
        ? nextCycleReference(current)
        : DateTime(current.start.year, current.start.month, current.start.day - 1);

    final newCycle = await AppDatabase.instance.supplierCycleContaining(
      supplierId,
      reference,
    );

    if (newCycle != null) {
      setState(() {
        _selectedCycle = newCycle;
        // Clear date filter when changing cycle
        _filterStart = null;
        _filterEnd = null;
        data = _load();
      });
    }
  }
  Future<void> _editEntry(Map<String, Object?> entry) async {
    final morning = TextEditingController(text: _money(entry['morning_qty']));
    final evening = TextEditingController(text: _money(entry['evening_qty']));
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
    await AppDatabase.instance.updateCollectionEntry(
      entryId: entry['id']! as int,
      morningQty: values[0],
      eveningQty: values[1],
    );
    if (mounted) setState(_reload);
  }

  Future<_SupplierDetailData> _load() async {
    final id = widget.supplier['id']! as int;

    // Get the current cycle if none selected
    final currentCycle = await AppDatabase.instance.supplierCycleContaining(
      id,
      DateTime.now(),
    );

    // Use selected cycle or fall back to current cycle
    final cycle = _selectedCycle ?? currentCycle;

    // Summary is always calculated from the selected billing cycle (not affected by date filter)
    final status = cycle == null
        ? null
        : await AppDatabase.instance.supplierCycleStatus(id, cycle);

    // Daily history uses date filter if set, otherwise shows all entries in the selected cycle
    final hasFilter = _filterStart != null && _filterEnd != null;
    final history = hasFilter
        ? await AppDatabase.instance.supplierHistoryForRange(
            id,
            _filterStart!,
            _filterEnd!,
          )
        : cycle != null
            ? await AppDatabase.instance.supplierHistoryForRange(
                id,
                cycle.start,
                cycle.end,
              )
            : await AppDatabase.instance.supplierHistory(id);

    return _SupplierDetailData(
      history: history,
      cycle: cycle,
      status: status,
    );
  }

  Future<void> _editSupplier() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddSupplierPage(supplier: widget.supplier),
      ),
    );
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _deleteSupplier() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete supplier?'),
        content: const Text('This cannot be undone.'),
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
    await AppDatabase.instance.deleteSupplier(widget.supplier['id']! as int);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_SupplierDetailData>(
    future: data,
    builder: (context, snapshot) {
      if (!snapshot.hasData)
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      final value = snapshot.data!;
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.supplier['name']! as String),
          actions: [
            IconButton(
              tooltip: 'Edit supplier',
              icon: const Icon(Icons.edit),
              onPressed: _editSupplier,
            ),
            IconButton(
              tooltip: 'Delete supplier',
              icon: const Icon(Icons.delete),
              onPressed: _deleteSupplier,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Billing Cycle Selector - controls the financial summary
            BillingCycleSelector(
              cycle: value.cycle,
              onPrevious: () => _navigateCycle(-1),
              onNext: () => _navigateCycle(1),
              color: MilkBuddyColors.collection,
              isPaid: value.status != null && value.status!['remaining'] == 0,
            ),
            const SizedBox(height: 16),
            if (value.status != null)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  MilkBuddyStatCard(
                    label: 'Milk',
                    value: '${_money(value.status!['litres'])} L',
                    color: MilkBuddyColors.collection,
                  ),
                  MilkBuddyStatusBadge(
                    label: 'Paid',
                    value: '₹${_money(value.status!['paid'])}',
                    pending: false,
                  ),
                  MilkBuddyStatusBadge(
                    label: 'Pending',
                    value: '₹${_money(value.status!['remaining'])}',
                    pending: true,
                  ),
                ],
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
                if (value.cycle != null) {
                  final constrainedStart = start.isBefore(value.cycle!.start)
                      ? value.cycle!.start
                      : start;
                  final constrainedEnd = end.isAfter(value.cycle!.end)
                      ? value.cycle!.end
                      : end;
                  _setDateRange(constrainedStart, constrainedEnd);
                } else {
                  _setDateRange(start, end);
                }
              },
              onClear: _clearFilter,
              color: MilkBuddyColors.collection,
            ),
            const SizedBox(height: 8),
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
                rows: value.history.map((entry) {
                  final total =
                      ((entry['morning_qty'] as num?) ?? 0) +
                      ((entry['evening_qty'] as num?) ?? 0);
                  return DataRow(
                    onSelectChanged: (_) => _editEntry(entry),
                    cells: [
                      DataCell(Text(entry['date']! as String)),
                      DataCell(Text(_money(entry['morning_qty']))),
                      DataCell(Text(_money(entry['evening_qty']))),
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

class AddSupplierPage extends StatefulWidget {
  const AddSupplierPage({super.key, this.supplier});
  final Map<String, Object?>? supplier;
  @override
  State<AddSupplierPage> createState() => _AddSupplierPageState();
}

class _AddSupplierPageState extends State<AddSupplierPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final village = TextEditingController();
  final morning = TextEditingController(text: '0');
  final evening = TextEditingController(text: '0');
  final rate = TextEditingController();
  late DateTime startDate;
  late DateTime endDate;
  late final TextEditingController start;
  late final TextEditingController end;
  String shifts = 'both';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final supplier = widget.supplier;
    name.text = supplier?['name'] as String? ?? '';
    phone.text = supplier?['phone'] as String? ?? '';
    village.text = supplier?['village'] as String? ?? '';
    shifts = supplier?['shifts'] as String? ?? 'both';
    morning.text = _money(supplier?['default_qty_morning']);
    evening.text = _money(supplier?['default_qty_evening']);
    rate.text = _money(supplier?['current_rate']);
    final startDay = supplier?['billing_start_day'] as int? ?? 1;
    final endDay = supplier?['billing_end_day'] as int? ??
        DateTime(now.year, now.month + 1, 0).day;
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    startDate = DateTime(now.year, now.month, startDay.clamp(1, lastDay));
    endDate = DateTime(now.year, now.month, endDay.clamp(1, lastDay));
    start = TextEditingController(text: _friendlyDate(startDate));
    end = TextEditingController(text: _friendlyDate(endDate));
  }

  String _friendlyDate(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';

  Future<void> _pickBillingDate({required bool isStart}) async {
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

  @override
  void dispose() {
    for (final c in [name, phone, village, morning, evening, rate, start, end])
      c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty || double.tryParse(rate.text) == null) return;
    final values = {
      'name': name.text,
      'phone': phone.text,
      'village': village.text,
      'shifts': shifts,
      'morningQuantity': double.tryParse(morning.text) ?? 0,
      'eveningQuantity': double.tryParse(evening.text) ?? 0,
      'rate': double.parse(rate.text),
      'billingStart': startDate.day,
      'billingEnd': endDate.day,
    };
    if (widget.supplier == null) {
      await AppDatabase.instance.saveSupplier(
        name: values['name']! as String,
        phone: values['phone']! as String,
        village: values['village']! as String,
        shifts: values['shifts']! as String,
        morningQuantity: values['morningQuantity']! as double,
        eveningQuantity: values['eveningQuantity']! as double,
        rate: values['rate']! as double,
        billingStart: values['billingStart']! as int,
        billingEnd: values['billingEnd']! as int,
      );
    } else {
      await AppDatabase.instance.updateSupplier(
        supplierId: widget.supplier!['id']! as int,
        name: values['name']! as String,
        phone: values['phone']! as String,
        village: values['village']! as String,
        shifts: values['shifts']! as String,
        morningQuantity: values['morningQuantity']! as double,
        eveningQuantity: values['eveningQuantity']! as double,
        rate: values['rate']! as double,
        billingStart: values['billingStart']! as int,
        billingEnd: values['billingEnd']! as int,
      );
    }
    if (mounted) Navigator.pop(context, widget.supplier != null);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.supplier == null ? 'Add Supplier' : 'Edit Supplier'),
    ),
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
          decoration: const InputDecoration(labelText: 'Phone'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: village,
          decoration: const InputDecoration(labelText: 'Village / location'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: shifts,
          decoration: const InputDecoration(labelText: 'Shifts'),
          items: const [
            DropdownMenuItem(value: 'morning', child: Text('Morning only')),
            DropdownMenuItem(value: 'evening', child: Text('Evening only')),
            DropdownMenuItem(value: 'both', child: Text('Morning and evening')),
          ],
          onChanged: (v) => setState(() => shifts = v!),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: morning,
                decoration: const InputDecoration(labelText: 'Morning default'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: evening,
                decoration: const InputDecoration(labelText: 'Evening default'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: rate,
          decoration: const InputDecoration(labelText: 'Rate per litre'),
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
                  labelText: 'Billing starts',
                  suffixIcon: const Icon(
                    Icons.calendar_month,
                    color: MilkBuddyColors.collection,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: end,
                readOnly: true,
                onTap: () => _pickBillingDate(isStart: false),
                decoration: const InputDecoration(
                  labelText: 'Billing ends',
                  suffixIcon: const Icon(
                    Icons.calendar_month,
                    color: MilkBuddyColors.collection,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('Save supplier'),
        ),
      ],
    ),
  );
}

class SupplierPaymentDetailsPage extends StatelessWidget {
  const SupplierPaymentDetailsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Supplier Payments')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.activeSuppliers(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        return ListView(
          children: snapshot.data!
              .map(
                (supplier) => ListTile(
                  title: Text(supplier['name']! as String),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SupplierPaymentPage(supplier: supplier),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    ),
  );
}

class SupplierPaymentPage extends StatefulWidget {
  const SupplierPaymentPage({super.key, required this.supplier});
  final Map<String, Object?> supplier;
  @override
  State<SupplierPaymentPage> createState() => _SupplierPaymentPageState();
}

class _SupplierPaymentPageState extends State<SupplierPaymentPage> {
  late Future<List<Map<String, Object?>>> payments;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => payments = AppDatabase.instance.supplierPaymentHistory(
    widget.supplier['id']! as int,
  );

  void _refreshList() {
    if (!mounted) return;
    setState(_reload);
  }

  Future<void> _editPayment(Map<String, Object?> payment) async {
    final controller = TextEditingController(
      text: _money(payment['payment_amount']),
    );
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit supplier payment'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Amount'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, double.tryParse(controller.text)),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value <= 0) return;
    await AppDatabase.instance.updateSupplierPayment(
      paymentId: payment['id']! as int,
      supplierId: widget.supplier['id']! as int,
      amount: value,
      date: DateTime.parse(payment['payment_date']! as String),
      startingCycle: BillingCycle(
        start: DateTime.parse(payment['billing_period_start']! as String),
        end: DateTime.parse(payment['billing_period_end']! as String),
      ),
    );
    _refreshList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.supplier['name']! as String)),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: payments,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _CollectionAction(
            label: 'Update Payment',
            icon: Icons.edit,
            onTap: () => _showPayment(context),
          ),
          _CollectionAction(
            label: 'Remaining Payment',
            icon: Icons.account_balance_wallet,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    SupplierRemainingPage(supplier: widget.supplier),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Payment history', style: TextStyle(fontSize: 20)),
          if (!snapshot.hasData)
            const Center(child: CircularProgressIndicator())
          else if (snapshot.data!.isEmpty)
            const Text('No payments recorded yet.')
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
                        icon: const Icon(Icons.edit),
                        onPressed: () => _editPayment(payment),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete payment?'),
                              content: const Text('This cannot be undone.'),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (yes == true) {
                            await AppDatabase.instance.deleteSupplierPayment(
                              payment['id']! as int,
                            );
                            _refreshList();
                          }
                        },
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
  Future<void> _showPayment(BuildContext context) async {
    final cycles = await AppDatabase.instance.supplierPendingCycles(
      widget.supplier['id']! as int,
    );
    if (!mounted) return;

    // Get all cycles (pending + current)
    final cyclesList = cycles.map((item) => item['cycle']! as BillingCycle).toList();
    if (cyclesList.isEmpty) {
      final current = await AppDatabase.instance.supplierCycleContaining(
        widget.supplier['id']! as int,
        DateTime.now(),
      );
      if (current != null) cyclesList.add(current);
    }

    if (cyclesList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No supplier billing cycles are available.'),
        ),
      );
      return;
    }

    final remaining = cycles.fold<num>(
      0,
      (total, item) => total + (item['remaining']! as num),
    );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => _SupplierQuickPaymentDialog(
        remaining: remaining,
        cycles: cyclesList,
        defaultCycle: cyclesList.first,
      ),
    );

    if (!mounted) return;
    if (result != null && result['amount'] != null && result['amount'] > 0) {
      await AppDatabase.instance.recordSupplierPayment(
        supplierId: widget.supplier['id']! as int,
        amount: result['amount'],
        date: DateTime.now(),
        startingCycle: result['cycle'],
      );
      _refreshList();
    }
  }
}

class _SupplierQuickPaymentDialog extends StatefulWidget {
  const _SupplierQuickPaymentDialog({
    required this.remaining,
    required this.cycles,
    required this.defaultCycle,
  });

  final num remaining;
  final List<BillingCycle> cycles;
  final BillingCycle defaultCycle;

  @override
  State<_SupplierQuickPaymentDialog> createState() => _SupplierQuickPaymentDialogState();
}

class _SupplierQuickPaymentDialogState extends State<_SupplierQuickPaymentDialog> {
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
      title: const Text('Payment to supplier'),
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
                child: Text(_cycle(cycle)),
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

class SupplierRemainingPage extends StatelessWidget {
  const SupplierRemainingPage({super.key, required this.supplier});
  final Map<String, Object?> supplier;
  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: AppDatabase.instance.supplierPendingCycles(
          supplier['id']! as int,
        ),
        builder: (context, snapshot) {
          final cycles = snapshot.data ?? const [];
          return Scaffold(
            appBar: AppBar(title: const Text('Remaining supplier payment')),
            body: !snapshot.hasData
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    children: cycles.map((item) {
                      final cycle = item['cycle']! as BillingCycle;
                      return ListTile(
                        title: Text(_cycle(cycle)),
                        subtitle: Text('₹${_money(item['remaining'])} pending'),
                      );
                    }).toList(),
                  ),
          );
        },
      );
}

class CollectionReportsPage extends StatefulWidget {
  const CollectionReportsPage({super.key});
  @override
  State<CollectionReportsPage> createState() => _CollectionReportsPageState();
}

class _CollectionReportsPageState extends State<CollectionReportsPage> {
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
    report = AppDatabase.instance.collectionReportForRange(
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
      appBar: AppBar(title: const Text('Collection Reports')),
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
          label: Text('${_friendly(startDate)} - ${_friendly(endDate)}'),
          style: OutlinedButton.styleFrom(
            foregroundColor: MilkBuddyColors.collection,
            side: const BorderSide(color: MilkBuddyColors.collectionBorder),
            alignment: Alignment.centerLeft,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MilkBuddyStatCard(
                label: 'Suppliers',
                value: '${(totals['suppliers'] as num?)?.toInt() ?? 0}',
                color: MilkBuddyColors.collection,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MilkBuddyStatCard(
                label: 'Milk collected',
                value: '${_money(totals['litres'])} L',
                color: MilkBuddyColors.collection,
              ),
            ),
          ],
        ),
        MilkBuddyStatCard(
          label: 'Value collected',
          value: '₹${_money(totals['value'])}',
          color: MilkBuddyColors.collection,
        ),
        const SizedBox(height: 12),
        Text(
          'Supplier breakdown',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const Text('No collection entries for this date range.')
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Supplier')),
                DataColumn(label: Text('Days')),
                DataColumn(label: Text('Milk collected')),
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

class _SupplierDetailData {
  const _SupplierDetailData({
    required this.history,
    required this.cycle,
    required this.status,
  });
  final List<Map<String, Object?>> history;
  final BillingCycle? cycle;
  final Map<String, num>? status;
}

String _friendly(DateTime date) => '${date.day}/${date.month}/${date.year}';
String _money(Object? value) => ((value as num?) ?? 0)
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.00$'), '');
String _cycle(BillingCycle cycle) =>
    '${_friendly(cycle.start)} - ${_friendly(cycle.end)}';
