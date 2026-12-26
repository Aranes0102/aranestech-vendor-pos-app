import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../sales_wallet/data/sales_wallet_repository.dart';
import '../data/expenses_repository.dart';
import '../domain/expense_models.dart';

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  static const _ranges = [
    ('today', 'Ngayon'),
    ('yesterday', 'Kahapon'),
    ('week', '7 Araw'),
    ('month', '30 Araw'),
    ('all', 'Lahat'),
  ];

  void _toast(BuildContext context, String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _showExpenseForm(
    BuildContext context,
    WidgetRef ref,
    Map<String, String> categories, {
    ExpenseItem? existing,
  }) async {
    final todayPh = DateFormat('yyyy-MM-dd').format(
      DateTime.now().toUtc().add(const Duration(hours: 8)),
    );
    String category = existing?.category ?? categories.keys.first;
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final amtCtrl = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(2) : '',
    );
    final dateCtrl = TextEditingController(text: existing?.spentAt ?? todayPh);
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            0,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Magtala ng Gastos' : 'I-edit ang Gastos',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: categories.containsKey(category)
                      ? category
                      : categories.keys.first,
                  decoration: const InputDecoration(labelText: 'Uri ng Gastos'),
                  items: [
                    for (final e in categories.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheet(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Paglalarawan (hal. Yelo, Kuryente) *',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: amtCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Halaga (₱) *'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: dateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Petsa (YYYY-MM-DD)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Note (optional)'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    final amt = parseDouble(amtCtrl.text);
                    if (descCtrl.text.trim().isEmpty || amt <= 0) {
                      _toast(
                        context,
                        'Ilagay ang paglalarawan at tamang halaga.',
                        error: true,
                      );
                      return;
                    }
                    try {
                      final repo = ref.read(expensesRepositoryProvider);
                      if (existing == null) {
                        await repo.createExpense(
                          category: category,
                          description: descCtrl.text,
                          amount: amt,
                          spentAt: dateCtrl.text.trim(),
                          notes: notesCtrl.text,
                        );
                      } else {
                        await repo.updateExpense(
                          id: existing.id,
                          category: category,
                          description: descCtrl.text,
                          amount: amt,
                          spentAt: dateCtrl.text.trim(),
                          notes: notesCtrl.text,
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(extractApiError(e)),
                            backgroundColor: AppTheme.danger,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(existing == null ? 'I-save ang Gastos' : 'I-update'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(expensesProvider);
      ref.invalidate(vendorAnalyticsProvider);
      if (context.mounted) {
        _toast(
          context,
          existing == null ? 'Naitala ang gastos!' : 'Na-update ang gastos!',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(expensesRangeProvider);
    final async = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gastos (Expenses)')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final cats =
              async.value?.categories ?? ExpensesOverview.defaultCategories;
          _showExpenseForm(context, ref, cats);
        },
        icon: const Icon(Icons.add),
        label: const Text('Magtala'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              children: [
                for (final r in _ranges)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(r.$2),
                      selected: range == r.$1,
                      onSelected: (_) =>
                          ref.read(expensesRangeProvider.notifier).setRange(r.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(extractApiError(e))),
              data: (ov) => RefreshIndicator(
                onRefresh: () async => ref.invalidate(expensesProvider),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                  children: [
                    Card(
                      color: AppTheme.slateDark,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kabuuang Gastos (${ov.rangeLabel})',
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              formatPeso(ov.total),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (ov.byCategory.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final e in ov.byCategory.entries)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${ov.categories[e.key] ?? e.key}: ${formatPeso(e.value)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (ov.expenses.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'Walang naitalang gastos sa panahong ito.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      )
                    else
                      for (final x in ov.expenses) ...[
                        Card(
                          child: ListTile(
                            onTap: () => _showExpenseForm(
                              context,
                              ref,
                              ov.categories,
                              existing: x,
                            ),
                            title: Text(
                              x.description,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${ov.categories[x.category] ?? x.category} • ${x.spentAt}'
                              '${x.notes.isNotEmpty ? '\n${x.notes}' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatPeso(x.amount),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.danger,
                                    fontSize: 15,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppTheme.danger,
                                    size: 19,
                                  ),
                                  onPressed: () async {
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Burahin ang gastos?'),
                                        content: Text('Burahin "${x.description}"?'),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx, false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx, true),
                                            style: FilledButton.styleFrom(
                                              backgroundColor: AppTheme.danger,
                                            ),
                                            child: const Text('Burahin'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (ok == true) {
                                      try {
                                        await ref
                                            .read(expensesRepositoryProvider)
                                            .deleteExpense(x.id);
                                        ref.invalidate(expensesProvider);
                                        ref.invalidate(vendorAnalyticsProvider);
                                        if (context.mounted) {
                                          _toast(context, 'Nabura ang gastos.');
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          _toast(
                                            context,
                                            extractApiError(e),
                                            error: true,
                                          );
                                        }
                                      }
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
