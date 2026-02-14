import 'package:flutter/foundation.dart';
import '../api/client.dart';
import 'auth_provider.dart';

class DataProvider with ChangeNotifier {
  final AuthProvider auth;
  List<Map<String, dynamic>> _transactions = [];
  double _monthlyBudget = 0;
  Map<String, int> _budgetRule = {'needs': 50, 'wants': 30, 'savings': 20};
  bool _loading = true;
  bool _hasInitiallyLoaded = false;
  String? _error;

  DataProvider({required this.auth}) {
    auth.addListener(_onAuthChange);
  }

  void _onAuthChange() {
    if (!auth.isAuthenticated) {
      _transactions = [];
      _monthlyBudget = 0;
      _budgetRule = {'needs': 50, 'wants': 30, 'savings': 20};
      _hasInitiallyLoaded = false;
    } else {
      fetchData();
    }
  }

  List<Map<String, dynamic>> get transactions => _transactions;
  double get monthlyBudget => _monthlyBudget;
  Map<String, int> get budgetRule => _budgetRule;
  bool get loading => _loading;
  String? get error => _error;

  double get balance => _transactions.fold(0.0, (s, t) => s + ((t['amount'] as num?) ?? 0).toDouble());

  double get dailyChange {
    final now = DateTime.now();
    return _transactions.where((t) {
      final d = DateTime.tryParse(t['date'] ?? '');
      return d != null && d.year == now.year && d.month == now.month && d.day == now.day && ((t['amount'] as num?) ?? 0) > 0;
    }).fold(0.0, (s, t) => s + ((t['amount'] as num?) ?? 0).toDouble());
  }

  Map<String, double> get monthSpending {
    final now = DateTime.now();
    final expenses = _transactions.where((t) {
      final amt = (t['amount'] as num?) ?? 0;
      final d = DateTime.tryParse(t['date'] ?? '');
      return amt < 0 && d != null && d.year == now.year && d.month == now.month;
    }).toList();
    double needs = 0, wants = 0, savings = 0, uncat = 0;
    for (final t in expenses) {
      final cat = t['category'] as String?;
      final amt = ((t['amount'] as num?) ?? 0).abs().toDouble();
      if (cat == 'needs') needs += amt;
      else if (cat == 'wants') wants += amt;
      else if (cat == 'savings') savings += amt;
      else uncat += amt;
    }
    wants += uncat;
    return {'needs': needs, 'wants': wants, 'savings': savings};
  }

  Map<String, double> get budgetLimits => {
        'needs': _monthlyBudget * (_budgetRule['needs'] ?? 50) / 100,
        'wants': _monthlyBudget * (_budgetRule['wants'] ?? 30) / 100,
        'savings': _monthlyBudget * (_budgetRule['savings'] ?? 20) / 100,
      };

  Future<void> fetchData() async {
    if (!auth.isAuthenticated) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _transactions = (await ApiClient.getTransactions()).map((e) => e as Map<String, dynamic>).toList();
      final budget = await ApiClient.getBudget();
      if (budget != null) {
        _monthlyBudget = ((budget['monthlyBudget'] as num?) ?? 0).toDouble();
        final rule = budget['budgetRule'] as Map<String, dynamic>?;
        if (rule != null) {
          _budgetRule = {
            'needs': (rule['needs'] as num?)?.toInt() ?? 50,
            'wants': (rule['wants'] as num?)?.toInt() ?? 30,
            'savings': (rule['savings'] as num?)?.toInt() ?? 20,
          };
        }
      }
    } catch (e) {
      _error = e.toString();
      _transactions = [];
    }
    _loading = false;
    _hasInitiallyLoaded = true;
    notifyListeners();
  }

  bool get hasInitiallyLoaded => _hasInitiallyLoaded;

  void Function(String)? onError;

  Future<void> setMonthlyBudget(double val) async {
    final prev = _monthlyBudget;
    _monthlyBudget = val;
    notifyListeners();
    try {
      await ApiClient.putBudget({'monthlyBudget': val, 'budgetRule': _budgetRule});
    } catch (e) {
      _monthlyBudget = prev;
      notifyListeners();
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> setBudgetRule(Map<String, int> rule) async {
    final prev = Map<String, int>.from(_budgetRule);
    _budgetRule = rule;
    notifyListeners();
    try {
      await ApiClient.putBudget({'monthlyBudget': _monthlyBudget, 'budgetRule': rule});
    } catch (e) {
      _budgetRule = prev;
      notifyListeners();
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  /// Optimistic: add locally, navigate immediately, sync in background.
  Future<Map<String, dynamic>> addTransaction(Map<String, dynamic> t) async {
    final icon = t['type'] == 'paid' ? 'wallet' : 'dollar';
    final category = t['type'] == 'paid' ? (t['category'] ?? 'wants') : null;
    final amt = (t['amount'] as num).toDouble();
    final signed = t['type'] == 'paid' ? -amt : amt;
    final optimistic = {
      'id': 'pending-${DateTime.now().millisecondsSinceEpoch}',
      'name': t['name'],
      'type': t['type'],
      'amount': signed,
      'icon': t['icon'] ?? icon,
      'category': category,
      'date': DateTime.now().toIso8601String(),
    };
    _transactions = [optimistic, ..._transactions];
    notifyListeners();

    final body = {
      'name': t['name'],
      'type': t['type'],
      'amount': amt,
      'icon': t['icon'] ?? icon,
      if (category != null) 'category': category,
    };
    try {
      final added = await ApiClient.addTransaction(body);
      _transactions = _transactions.map((x) => x['id'] == optimistic['id'] ? added : x).toList();
      notifyListeners();
      return added;
    } catch (e) {
      _transactions = _transactions.where((x) => x['id'] != optimistic['id']).toList();
      notifyListeners();
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
      rethrow;
    }
  }

  /// Optimistic: update locally, sync in background.
  Future<void> updateTransaction(String id, Map<String, dynamic> t) async {
    final amt = (t['amount'] as num).toDouble().abs();
    final body = {
      'name': t['name'],
      'type': t['type'],
      'amount': amt,
      'icon': t['icon'] ?? 'wallet',
      'category': t['type'] == 'paid' ? (t['category'] ?? 'wants') : null,
    };
    final prev = _transactions.firstWhere((x) => x['id'] == id);
    final optimistic = {...prev, ...t, 'amount': t['type'] == 'paid' ? -(t['amount'] as num).toDouble() : (t['amount'] as num).toDouble()};
    _transactions = _transactions.map((x) => x['id'] == id ? optimistic : x).toList();
    notifyListeners();

    try {
      final updated = await ApiClient.updateTransaction(id, body);
      _transactions = _transactions.map((x) => x['id'] == id ? updated : x).toList();
      notifyListeners();
    } catch (e) {
      _transactions = _transactions.map((x) => x['id'] == id ? prev : x).toList();
      notifyListeners();
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
      rethrow;
    }
  }

  /// Optimistic: remove locally, sync in background.
  Future<void> deleteTransaction(String id) async {
    final removed = _transactions.where((x) => x['id'] == id).toList();
    _transactions = _transactions.where((x) => x['id'] != id).toList();
    notifyListeners();

    try {
      await ApiClient.deleteTransaction(id);
    } catch (e) {
      _transactions = [...removed, ..._transactions];
      notifyListeners();
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
      rethrow;
    }
  }
}
