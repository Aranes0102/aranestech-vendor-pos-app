import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../data/credit_repository.dart';
import '../domain/credit_models.dart';

class CreditScreen extends ConsumerStatefulWidget {
  const CreditScreen({super.key});

  @override
  ConsumerState<CreditScreen> createState() => _CreditScreenState();
}

class _CreditScreenState extends ConsumerState<CreditScreen> {
  String _search = '';

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _showAddCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final openingCtrl = TextEditingController();
    final limitCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bagong Suki sa Lista'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Pangalan *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone (optional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: openingCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Dating Utang (optional ₱)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: limitCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Credit Limit (0 = walang limit)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Idagdag'),
          ),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    try {
      await ref.read(creditRepositoryProvider).createAccount(
            name: nameCtrl.text,
            phone: phoneCtrl.text,
            openingBalance: parseDouble(openingCtrl.text),
            creditLimit: parseDouble(limitCtrl.text),
          );
      ref.invalidate(creditOverviewProvider);
      _toast('Nasa lista na si ${nameCtrl.text.trim()}.');
    } catch (e) {
      _toast(extractApiError(e), error: true);
    }
  }

  Future<void> _showAccountDetail(CreditAccount acc) async {
    CreditDetail? detail;
    try {
      detail =
          await ref.read(creditRepositoryProvider).fetchAccountDetail(acc.id);
    } catch (e) {
      _toast(extractApiError(e), error: true);
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (ctx, scrollCtrl) {
          final a = detail!.account;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.name,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (a.phone.isNotEmpty)
                                Text(
                                  a.phone,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Natitirang Utang',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            Text(
                              formatPeso(a.balance),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: a.balance > 0
                                    ? AppTheme.danger
                                    : AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (a.balance > 0)
                      FilledButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _showPaymentDialog(a);
                        },
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Tanggapin ang Bayad'),
                      ),
                    const SizedBox(height: 10),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'History ng Utang / Bayad',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              Expanded(
                child: detail.entries.isEmpty
                    ? const Center(child: Text('Walang history pa.'))
                    : ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                        itemCount: detail.entries.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final e = detail!.entries[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: e.isPayment
                                  ? AppTheme.primary.withValues(alpha: 0.14)
                                  : AppTheme.danger.withValues(alpha: 0.12),
                              child: Icon(
                                e.isPayment
                                    ? Icons.south_west
                                    : Icons.north_east,
                                size: 16,
                                color: e.isPayment
                                    ? AppTheme.primary
                                    : AppTheme.danger,
                              ),
                            ),
                            title: Text(
                              e.isPayment
                                  ? 'Bayad (${e.method.toUpperCase()})'
                                  : (e.type == 'opening'
                                      ? 'Dating Utang'
                                      : 'Dagdag Utang'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              '${formatDateTimePh(e.createdAt)}'
                              '${e.remarks.isNotEmpty ? ' • ${e.remarks}' : ''}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${e.isPayment ? '-' : '+'}${formatPeso(e.amount)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: e.isPayment
                                        ? AppTheme.primary
                                        : AppTheme.danger,
                                  ),
                                ),
                                Text(
                                  'Bal: ${formatPeso(e.balanceAfter)}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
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

  Future<void> _showPaymentDialog(CreditAccount acc) async {
    final amtCtrl = TextEditingController(text: acc.balance.toStringAsFixed(2));
    final remarksCtrl = TextEditingController();
    String method = 'cash';
    bool isFull = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Bayad ni ${acc.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Kabuuan: ${formatPeso(acc.balance)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Buong Bayad'),
                  value: isFull,
                  onChanged: (v) {
                    setDlg(() {
                      isFull = v;
                      if (v) amtCtrl.text = acc.balance.toStringAsFixed(2);
                    });
                  },
                ),
                if (!isFull) ...[
                  TextField(
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Halaga (₱)'),
                  ),
                  const SizedBox(height: 10),
                ],
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'cash', label: Text('Cash')),
                    ButtonSegment(value: 'gcash', label: Text('GCash')),
                    ButtonSegment(value: 'maya', label: Text('Maya')),
                  ],
                  selected: {method},
                  onSelectionChanged: (s) => setDlg(() => method = s.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: remarksCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Remarks (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('I-record ang Bayad'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final amount = isFull ? acc.balance : parseDouble(amtCtrl.text);
    if (amount <= 0) {
      _toast('Ilagay ang tamang halaga.', error: true);
      return;
    }
    try {
      final msg = await ref.read(creditRepositoryProvider).recordPayment(
            accountId: acc.id,
            amount: amount,
            method: method,
            remarks: remarksCtrl.text,
            full: isFull,
          );
      ref.invalidate(creditOverviewProvider);
      _toast(msg);
    } catch (e) {
      _toast(extractApiError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(creditOverviewProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(creditOverviewProvider),
      child: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(extractApiError(e), textAlign: TextAlign.center),
          ),
        ),
        data: (overview) {
          final filtered = overview.accounts.where((a) {
            if (_search.isEmpty) return true;
            return a.name.toLowerCase().contains(_search) ||
                a.phone.toLowerCase().contains(_search);
          }).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 88),
            children: [
              Card(
                color: AppTheme.slateDark,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Kabuuang Utang',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatPeso(overview.totalUtang),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${overview.accountsWithBalance} may utang • ${overview.totalAccounts} suki',
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _showAddCustomer,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          backgroundColor: AppTheme.primary,
                        ),
                        icon: const Icon(Icons.person_add_alt_1, size: 18),
                        label: const Text('Bagong Suki'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Maghanap ng suki...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 10),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Walang suki sa lista.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                )
              else
                for (final a in filtered) ...[
                  Card(
                    child: ListTile(
                      onTap: () => _showAccountDetail(a),
                      leading: CircleAvatar(
                        backgroundColor: a.balance > 0
                            ? AppTheme.danger.withValues(alpha: 0.12)
                            : AppTheme.primary.withValues(alpha: 0.12),
                        child: Text(
                          a.name.isNotEmpty ? a.name[0].toUpperCase() : '?',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: a.balance > 0
                                ? AppTheme.danger
                                : AppTheme.primary,
                          ),
                        ),
                      ),
                      title: Text(
                        a.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        a.phone.isNotEmpty ? a.phone : 'Walang phone #',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPeso(a.balance),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: a.balance > 0
                                  ? AppTheme.danger
                                  : AppTheme.primary,
                            ),
                          ),
                          if (a.balance > 0)
                            const Text(
                              'Tap to pay',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          );
        },
      ),
    );
  }
}
