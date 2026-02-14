import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/data_provider.dart';
import '../utils/format.dart';
import '../utils/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _editBudget = false;
  final _budgetController = TextEditingController();
  final _needsController = TextEditingController();
  final _wantsController = TextEditingController();
  final _savingsController = TextEditingController();

  @override
  void dispose() {
    _budgetController.dispose();
    _needsController.dispose();
    _wantsController.dispose();
    _savingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final data = context.watch<DataProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => context.go('/')),
        title: const Text('Settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.person, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?['name'] ?? 'User', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppTheme.text)),
                      Text(user?['email'] ?? '', style: const TextStyle(fontSize: 14, color: AppTheme.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text('Monthly salary / budget', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.text)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(data.monthlyBudget > 0 ? formatINR(data.monthlyBudget) : 'Not set', style: const TextStyle(fontSize: 18, color: AppTheme.text)),
              TextButton(
                onPressed: () {
                  _budgetController.text = data.monthlyBudget > 0 ? data.monthlyBudget.toStringAsFixed(0) : '';
                  setState(() => _editBudget = true);
                },
                child: const Text('Edit'),
              ),
            ],
          ),
          if (_editBudget) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _budgetController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppTheme.text),
                    decoration: InputDecoration(
                      hintText: 'e.g. 50000',
                      hintStyle: const TextStyle(color: AppTheme.muted),
                      filled: true,
                      fillColor: AppTheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusSm), borderSide: const BorderSide(color: AppTheme.border)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusSm), borderSide: const BorderSide(color: AppTheme.border)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: () => setState(() => _editBudget = false),
                  child: const Text('Cancel', style: TextStyle(color: AppTheme.muted)),
                ),
                GestureDetector(
                  onTap: () {
                    final v = double.tryParse(_budgetController.text) ?? 0;
                    data.setMonthlyBudget(v).catchError((_) {});
                    setState(() => _editBudget = false);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(gradient: AppTheme.primaryGradient, borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                    child: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ],
          const Text('Your income to split across Needs, Wants & Savings.', style: TextStyle(fontSize: 14, color: AppTheme.muted)),
          const SizedBox(height: 24),
          Text('Split', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('${data.budgetRule['needs']}% Needs - ${data.budgetRule['wants']}% Wants - ${data.budgetRule['savings']}% Savings', style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary)),
          const SizedBox(height: 20),
          const Text('THIS MONTH', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.muted)),
          const SizedBox(height: 12),
          _BudgetCard(label: 'Needs', pct: data.budgetRule['needs']!, limit: data.budgetLimits['needs']!, spent: data.monthSpending['needs']!, desc: 'Rent, food, utilities, insurance'),
          _BudgetCard(label: 'Wants', pct: data.budgetRule['wants']!, limit: data.budgetLimits['wants']!, spent: data.monthSpending['wants']!, desc: 'Dining out, fun, subscriptions'),
          _BudgetCard(label: 'Savings', pct: data.budgetRule['savings']!, limit: data.budgetLimits['savings']!, spent: data.monthSpending['savings']!, desc: 'Emergency fund, investments', invert: true),
          const SizedBox(height: 32),
          ListTile(
            leading: const Icon(Icons.home_rounded),
            title: const Text('Home'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long_rounded),
            title: const Text('Transactions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/transactions'),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () async {
              await auth.logout();
              if (mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.danger),
          ),
        ],
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  final String label;
  final int pct;
  final double limit;
  final double spent;
  final String desc;
  final bool invert;

  const _BudgetCard({required this.label, required this.pct, required this.limit, required this.spent, required this.desc, this.invert = false});

  @override
  Widget build(BuildContext context) {
    final left = (limit - spent).clamp(0.0, double.infinity);
    final over = spent > limit;
    final overAmt = spent - limit;
    final displayVal = over ? (invert ? '+${formatINR(overAmt)}' : '-${formatINR(overAmt)}') : formatINR(left);
    final pctVal = limit > 0 ? (spent / limit * 100).clamp(0.0, 100.0) : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: over ? AppTheme.danger.withOpacity(0.3) : AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$label — $pct%', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(displayVal, style: TextStyle(fontWeight: FontWeight.w600, color: over ? AppTheme.danger : AppTheme.success)),
            ],
          ),
          Text(desc, style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pctVal / 100,
              backgroundColor: Colors.white.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation(over ? AppTheme.danger : AppTheme.accent),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            limit > 0 ? (over ? '${formatINR(limit)} allotted for ${label.toLowerCase()} — ${formatINR(spent)} spent (over by ${formatINR(overAmt)})' : '${formatINR(limit)} allotted — ${formatINR(spent)} spent')
                : '—',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
