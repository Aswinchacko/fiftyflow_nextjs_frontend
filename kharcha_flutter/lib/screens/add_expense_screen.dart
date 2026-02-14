import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/data_provider.dart';
import '../utils/format.dart';
import '../utils/app_theme.dart';

const _keys = [
  ['1', '2', '3'],
  ['4', '5', '6'],
  ['7', '8', '9'],
  ['.', '0', '⌫'],
];

class AddExpenseScreen extends StatefulWidget {
  final String? initialCategory;

  const AddExpenseScreen({super.key, this.initialCategory});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  String _amount = '0';
  final _noteController = TextEditingController();
  String _type = 'expense';
  String _category = 'wants';
  bool _wasVisible = false;

  void _resetIfReturning() {
    final isVisible = ModalRoute.of(context)?.isCurrent ?? false;
    if (isVisible && !_wasVisible) {
      _wasVisible = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {
          _amount = '0';
          _noteController.clear();
        });
      });
    } else if (!isVisible) {
      _wasVisible = false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null && ['needs', 'wants', 'savings'].contains(widget.initialCategory)) {
      _category = widget.initialCategory!;
    }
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

  void _submit() {
    final amt = double.tryParse(_amount) ?? 0;
    if (amt <= 0) return;
    final data = context.read<DataProvider>();
    data.addTransaction({
      'name': _noteController.text.trim().isEmpty ? (_type == 'expense' ? 'Expense' : 'Income') : _noteController.text.trim(),
      'type': _type == 'expense' ? 'paid' : 'received',
      'amount': amt,
      'icon': _type == 'expense' ? 'wallet' : 'dollar',
      'category': _type == 'expense' ? _category : null,
    }).catchError((_) {});
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    _resetIfReturning();
    final data = context.watch<DataProvider>();
    final amt = double.tryParse(_amount) ?? 0;
    final valid = amt > 0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => context.go('/')),
        title: const Text('Add Transaction', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: _TypeBtn(label: 'Expense', active: _type == 'expense', onTap: () => setState(() => _type = 'expense'))),
                      const SizedBox(width: 12),
                      Expanded(child: _TypeBtn(label: 'Income', active: _type == 'income', onTap: () => setState(() => _type = 'income'))),
                    ],
                  ),
                  if (_type == 'expense') ...[
                    const SizedBox(height: 16),
                    const Text('Category', style: TextStyle(fontSize: 14, color: AppTheme.muted)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _CatBtn(label: 'Needs', pct: data.budgetRule['needs']!, active: _category == 'needs', onTap: () => setState(() => _category = 'needs')),
                        const SizedBox(width: 8),
                        _CatBtn(label: 'Wants', pct: data.budgetRule['wants']!, active: _category == 'wants', onTap: () => setState(() => _category = 'wants')),
                        const SizedBox(width: 8),
                        _CatBtn(label: 'Savings', pct: data.budgetRule['savings']!, active: _category == 'savings', onTap: () => setState(() => _category = 'savings')),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text('₹$_amount', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, color: AppTheme.text, letterSpacing: AppTheme.letterSpacingTight, height: 1.05)),
                  Text('Balance ${formatINR(data.balance)}', style: const TextStyle(fontSize: 13, color: AppTheme.muted)),
                  const SizedBox(height: 12),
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
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.9,
                    children: _keys.expand((row) => row).map((key) {
                      return Material(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        child: InkWell(
                          onTap: () => _onKey(key),
                          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                          child: Center(
                            child: key == '⌫' ? const Icon(Icons.backspace_outlined, color: AppTheme.muted, size: 26) : Text(key, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w500, color: AppTheme.text, letterSpacing: AppTheme.letterSpacingBody)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
            child: GestureDetector(
              onTap: valid ? _submit : null,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  gradient: valid ? AppTheme.primaryGradient : null,
                  color: valid ? null : AppTheme.muted.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
                alignment: Alignment.center,
                child: const Text('Add', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TypeBtn({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.primaryGradient : null,
          color: active ? null : AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: active ? Colors.transparent : AppTheme.border),
        ),
        alignment: Alignment.center,
        child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: active ? Colors.white : AppTheme.muted)),
      ),
    );
  }
}

class _CatBtn extends StatelessWidget {
  final String label;
  final int pct;
  final bool active;
  final VoidCallback onTap;

  const _CatBtn({required this.label, required this.pct, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: active ? AppTheme.primaryGradient : null,
            color: active ? null : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            border: active ? null : Border.all(color: AppTheme.border),
          ),
          alignment: Alignment.center,
          child: Text('$label $pct%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : AppTheme.muted)),
        ),
      ),
    );
  }
}
