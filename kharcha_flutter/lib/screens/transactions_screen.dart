import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/data_provider.dart';
import '../utils/format.dart';
import '../utils/app_theme.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _search = '';

  void _showDeleteModal(BuildContext context, Map<String, dynamic> t, DataProvider data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).padding.bottom + 24, left: 24, right: 24, top: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Delete "${t['name']}"? This cannot be undone.', style: const TextStyle(fontSize: 16, color: AppTheme.textSecondary)),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
                    onPressed: () {
                      data.deleteTransaction(t['id']).catchError((_) {});
                      Navigator.pop(ctx);
                    },
                    child: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showEditModal(BuildContext context, Map<String, dynamic> t, DataProvider data) {
    Navigator.push(context, MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) => _EditTransactionScreen(tx: t, data: data, onDone: () => Navigator.pop(ctx)),
    ));
  }

  Map<String, List<Map<String, dynamic>>> _groupByDate(List<Map<String, dynamic>> list) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final t in list) {
      final d = DateTime.tryParse(t['date'] ?? '');
      if (d == null) continue;
      final day = DateTime(d.year, d.month, d.day);
      String label;
      if (day == today) label = 'Today';
      else if (day == yesterday) label = 'Yesterday';
      else label = formatDate(d);
      groups.putIfAbsent(label, () => []).add(t);
    }
    for (final list in groups.values) {
      list.sort((a, b) => (b['date'] ?? '').compareTo(a['date'] ?? ''));
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataProvider>();
    final filtered = _search.trim().isEmpty
        ? data.transactions
        : data.transactions.where((t) => (t['name'] ?? '').toString().toLowerCase().contains(_search.toLowerCase())).toList();
    final groups = _groupByDate(filtered);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => context.go('/')),
        title: const Text('Transactions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        actions: [IconButton(icon: const Icon(Icons.search), onPressed: () {})],
      ),
      body: Column(
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: InputDecoration(
                  hintText: 'Search...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: groups.isEmpty
                ? Center(child: Text(_search.isNotEmpty ? 'No matches' : 'No transactions', style: const TextStyle(color: AppTheme.muted)))
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: groups.entries.map((e) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.key, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.muted)),
                          const SizedBox(height: 8),
                          ...e.value.map((t) => _TxRow(
                                t: t,
                                onEdit: () => _showEditModal(context, t, data),
                                onDelete: () => _showDeleteModal(context, t, data),
                              )),
                          const SizedBox(height: 20),
                        ],
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EditTransactionScreen extends StatefulWidget {
  final Map<String, dynamic> tx;
  final DataProvider data;
  final VoidCallback onDone;

  const _EditTransactionScreen({required this.tx, required this.data, required this.onDone});

  @override
  State<_EditTransactionScreen> createState() => _EditTransactionScreenState();
}

class _EditTransactionScreenState extends State<_EditTransactionScreen> {
  late TextEditingController _noteController;
  late String _amount;
  late String _type;
  late String _category;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.tx['name'] ?? '');
    _amount = ((widget.tx['amount'] as num?) ?? 0).abs().toString();
    _type = widget.tx['type'] == 'received' ? 'income' : 'expense';
    _category = widget.tx['category'] ?? 'wants';
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _onKey(String key) {
    if (key == '⌫') {
      setState(() {
        final next = _amount.substring(0, (_amount.length - 1).clamp(0, _amount.length));
        _amount = next.isEmpty || next == '.' ? '0' : next;
      });
      return;
    }
    if (key == '.') {
      if (_amount.contains('.')) return;
      setState(() => _amount = _amount == '0' ? '0.' : '$_amount.');
      return;
    }
    setState(() {
      final dropZero = _amount == '0' && !_amount.contains('.');
      final combined = (dropZero ? '' : _amount) + key;
      final num = double.tryParse(combined);
      if (num == null || num > 99999999) return;
      _amount = combined;
    });
  }

  void _save() {
    final amt = double.tryParse(_amount) ?? 0;
    if (amt <= 0) return;
    widget.data.updateTransaction(widget.tx['id'], {
      'name': _noteController.text.trim().isEmpty ? (_type == 'expense' ? 'Expense' : 'Income') : _noteController.text.trim(),
      'type': _type == 'expense' ? 'paid' : 'received',
      'amount': amt,
      'icon': 'wallet',
      'category': _type == 'expense' ? _category : null,
    }).catchError((_) {});
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final amt = double.tryParse(_amount) ?? 0;
    const keys = [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['.', '0', '⌫']];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Transaction'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: widget.onDone),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _noteController,
              style: const TextStyle(color: AppTheme.text),
              decoration: InputDecoration(
                hintText: 'Note',
                hintStyle: const TextStyle(color: AppTheme.muted),
                filled: true,
                fillColor: AppTheme.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _EditTypeBtn(label: 'Expense', active: _type == 'expense', onTap: () => setState(() => _type = 'expense')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _EditTypeBtn(label: 'Income', active: _type == 'income', onTap: () => setState(() => _type = 'income')),
                ),
              ],
            ),
            if (_type == 'expense') ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  _CatBtn(label: 'Needs', active: _category == 'needs', onTap: () => setState(() => _category = 'needs')),
                  const SizedBox(width: 8),
                  _CatBtn(label: 'Wants', active: _category == 'wants', onTap: () => setState(() => _category = 'wants')),
                  const SizedBox(width: 8),
                  _CatBtn(label: 'Savings', active: _category == 'savings', onTap: () => setState(() => _category = 'savings')),
                ],
              ),
            ],
            const SizedBox(height: 24),
            Text('₹$_amount', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: AppTheme.text)),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: keys.expand((r) => r).map((key) {
                return Material(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  child: InkWell(
                    onTap: () => _onKey(key),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    child: Center(
                      child: key == '⌫'
                          ? const Icon(Icons.backspace_outlined, color: AppTheme.muted, size: 24)
                          : Text(key, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: AppTheme.text)),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: amt > 0 ? _save : null,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditTypeBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _EditTypeBtn({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.primaryGradient : null,
          color: active ? null : AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: active ? null : Border.all(color: AppTheme.border),
        ),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: active ? Colors.white : AppTheme.text)),
      ),
    );
  }
}

class _CatBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CatBtn({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            gradient: active ? AppTheme.primaryGradient : null,
            color: active ? null : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            border: active ? null : Border.all(color: AppTheme.border),
          ),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : AppTheme.text)),
        ),
      ),
    );
  }
}

class _TxRow extends StatelessWidget {
  final Map<String, dynamic> t;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TxRow({required this.t, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final amt = (t['amount'] as num?) ?? 0;
    final cat = t['category'] as String?;
    final typeStr = t['type'] == 'received' ? 'Received' : (cat != null ? '${cat[0].toUpperCase()}${cat.substring(1)} · Paid' : 'Paid');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          CircleAvatar(backgroundColor: AppTheme.surfaceElevated, child: Icon(Icons.account_balance_wallet_rounded, size: 20, color: AppTheme.muted)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t['name'] ?? 'Transaction', style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.text)),
                Text(typeStr, style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
              ],
            ),
          ),
          Text(formatINRShort(amt), style: TextStyle(fontWeight: FontWeight.w700, color: amt >= 0 ? AppTheme.success : AppTheme.danger)),
          IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: onEdit),
          IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: onDelete),
        ],
      ),
    );
  }
}
