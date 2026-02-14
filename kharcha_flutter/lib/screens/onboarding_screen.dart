import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/data_provider.dart';
import '../api/client.dart';
import '../utils/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 1;
  final _nameController = TextEditingController();
  final _budgetController = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    if (user != null && (user['name'] ?? '').toString().trim().isNotEmpty) _step = 2;
    _nameController.text = (user?['name'] ?? '').toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    setState(() => _loading = true);
    try {
      final updated = await ApiClient.putProfile({'name': name});
      if (updated != null) context.read<AuthProvider>().updateProfile(updated);
      setState(() => _step = 2);
    } catch (_) {}
    setState(() => _loading = false);
  }

  void _saveBudget() {
    final val = double.tryParse(_budgetController.text) ?? 0;
    if (val <= 0) return;
    context.read<DataProvider>().setMonthlyBudget(val).catchError((_) {});
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameController.text.trim();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _step == 1
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 48),
                    const Text('Hey there! 👋', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppTheme.text)),
                    const SizedBox(height: 16),
                    const Text('What should we call you?', style: TextStyle(fontSize: 16, color: AppTheme.textSecondary)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _nameController,
                      style: const TextStyle(color: AppTheme.text),
                      decoration: InputDecoration(
                        hintText: 'Your name',
                        hintStyle: const TextStyle(color: AppTheme.muted),
                        filled: true,
                        fillColor: AppTheme.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
                      ),
                    ),
                    const Spacer(),
                    _PrimaryBtn(onPressed: name.isEmpty || _loading ? null : _saveName, loading: _loading, label: 'Next'),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 48),
                    Text('Almost done, ${name.isNotEmpty ? name.split(' ').first : 'there'}!', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppTheme.text)),
                    const SizedBox(height: 16),
                    const Text('What\'s your monthly salary or budget? (₹)', style: TextStyle(fontSize: 16, color: AppTheme.textSecondary)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _budgetController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: AppTheme.text),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'e.g. 50,000',
                        hintStyle: const TextStyle(color: AppTheme.muted),
                        filled: true,
                        fillColor: AppTheme.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd), borderSide: const BorderSide(color: AppTheme.border)),
                      ),
                    ),
                    const Spacer(),
                    _PrimaryBtn(onPressed: _budgetController.text.isEmpty ? null : _saveBudget, loading: false, label: "Let's go"),
                  ],
                ),
        ),
      ),
    );
  }
}

class _PrimaryBtn extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool loading;
  final String label;

  const _PrimaryBtn({required this.onPressed, required this.loading, required this.label});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          gradient: onPressed != null ? AppTheme.primaryGradient : null,
          color: onPressed == null ? AppTheme.muted.withOpacity(0.3) : null,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        alignment: Alignment.center,
        child: Text(loading ? 'Saving...' : label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
      ),
    );
  }
}
