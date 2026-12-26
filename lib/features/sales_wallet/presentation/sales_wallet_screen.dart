import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/sales_wallet_repository.dart';
import '../domain/sales_wallet_models.dart';
import 'daily_sales_chart.dart';

enum _SalesWalletTab { analytics, wallet }

class SalesWalletScreen extends ConsumerStatefulWidget {
  const SalesWalletScreen({super.key});

  @override
  ConsumerState<SalesWalletScreen> createState() => _SalesWalletScreenState();
}

class _SalesWalletScreenState extends ConsumerState<SalesWalletScreen> {
  _SalesWalletTab _tab = _SalesWalletTab.analytics;

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _openCashoutSheet(VendorWallet wallet) async {
    final store = ref.read(authControllerProvider).session?.vendor;
    final amtCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: store?.cashoutAccountName ?? '');
    final numCtrl = TextEditingController(text: store?.cashoutGcashNumber ?? '');
    final emailCtrl = TextEditingController(text: store?.cashoutEmail ?? '');
    bool submitting = false;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final amt = parseDouble(amtCtrl.text);
          final net = (amt - wallet.cashoutProcessingFee).clamp(0, double.infinity);
          return Padding(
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
                  const Text(
                    'Request Cash Out (GCash)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Available: ${formatPeso(wallet.availableBalance)} • Min ${formatPeso(wallet.cashoutMinimum)} • Fee ${formatPeso(wallet.cashoutProcessingFee)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setSheet(() {}),
                    decoration: const InputDecoration(labelText: 'Halaga (₱)'),
                  ),
                  if (amt > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Matatanggap mo (bawas ${formatPeso(wallet.cashoutProcessingFee)} fee): ${formatPeso(net)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'GCash Account Name *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: numCtrl,
                    keyboardType: TextInputType.phone,
                    decoration:
                        const InputDecoration(labelText: 'GCash Number *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration:
                        const InputDecoration(labelText: 'Email (optional)'),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (amt < wallet.cashoutMinimum) {
                              _toast(
                                'Minimum cash out ay ${formatPeso(wallet.cashoutMinimum)}.',
                                error: true,
                              );
                              return;
                            }
                            if (nameCtrl.text.trim().isEmpty ||
                                numCtrl.text.trim().isEmpty) {
                              _toast(
                                'Ilagay ang Account Name at GCash Number.',
                                error: true,
                              );
                              return;
                            }
                            setSheet(() => submitting = true);
                            try {
                              final msg = await ref
                                  .read(salesWalletRepositoryProvider)
                                  .requestCashout(
                                    amount: amt,
                                    accountName: nameCtrl.text,
                                    gcashNumber: numCtrl.text,
                                    email: emailCtrl.text,
                                  );
                              if (ctx.mounted) Navigator.pop(ctx, true);
                              _toast(msg);
                            } catch (e) {
                              setSheet(() => submitting = false);
                              _toast(extractApiError(e), error: true);
                            }
                          },
                    child: Text(
                      submitting ? 'Ipinapadala...' : 'I-submit ang Cash Out',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok == true) {
      ref.invalidate(vendorWalletProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: SegmentedButton<_SalesWalletTab>(
            segments: const [
              ButtonSegment(
                value: _SalesWalletTab.analytics,
                icon: Icon(Icons.bar_chart_rounded, size: 18),
                label: Text('Sales Analytics'),
              ),
              ButtonSegment(
                value: _SalesWalletTab.wallet,
                icon: Icon(Icons.account_balance_wallet_outlined, size: 18),
                label: Text('E-Wallet'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(
          child: _tab == _SalesWalletTab.analytics
              ? _buildAnalytics()
              : _buildWallet(),
        ),
      ],
    );
  }

  Widget _buildAnalytics() {
    final async = ref.watch(vendorAnalyticsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(vendorAnalyticsProvider),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(extractApiError(e))),
        data: (a) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
          children: [
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    label: 'Benta Ngayon',
                    value: formatPeso(a.todayRevenue),
                    sub: '${a.todayOrders} orders',
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _KpiCard(
                    label: 'Net Ngayon',
                    value: formatPeso(a.todayNet),
                    sub: 'Gastos: ${formatPeso(a.todayExpenses)}',
                    color: AppTheme.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    label: 'Kabuuang Benta',
                    value: formatPeso(a.totalRevenue),
                    sub: '${a.completedOrders}/${a.totalOrders} tapos',
                    color: AppTheme.slateDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _KpiCard(
                    label: 'Kabuuang Net',
                    value: formatPeso(a.netIncome),
                    sub: 'Gastos: ${formatPeso(a.totalExpenses)}',
                    color: AppTheme.amber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Daily Sales Graph',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DailySalesChart(points: a.dailyReport),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Payment Breakdown',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final b in a.paymentBreakdown)
                      if (b.count > 0 || b.revenue > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${b.label} (${b.count})'),
                              Text(
                                formatPeso(b.revenue),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ),
            if (a.topProducts.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Top Products',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final p in a.topProducts.take(8))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text('${p.name} (${p.quantitySold}x)'),
                              ),
                              Text(
                                formatPeso(p.revenue),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWallet() {
    final async = ref.watch(vendorWalletProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(vendorWalletProvider),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(extractApiError(e))),
        data: (w) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
          children: [
            Card(
              color: AppTheme.slateDark,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Available Withdrawable Balance',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatPeso(w.availableBalance),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Incoming: ${formatPeso(w.incomingBalance)}  •  Pending Cashout: ${formatPeso(w.pendingCashout)}',
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 12,
                      ),
                    ),
                    if (w.nextSettlementSchedule.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Next cutoff (less ${w.withdrawableFeePercent.toStringAsFixed(0)}%): ${w.nextSettlementSchedule}',
                        style: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: w.availableBalance >= w.cashoutMinimum
                          ? () => _openCashoutSheet(w)
                          : null,
                      icon: const Icon(Icons.send_to_mobile),
                      label: Text(
                        w.availableBalance >= w.cashoutMinimum
                            ? 'Request Cash Out'
                            : 'Min Cash Out: ${formatPeso(w.cashoutMinimum)}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    label: 'Cash Counter',
                    value: formatPeso(w.cashCounterInflow),
                    sub: 'Direct cash',
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _KpiCard(
                    label: 'Unpaid Utang',
                    value: formatPeso(w.utangUnpaidTotal),
                    sub: 'Receivable',
                    color: AppTheme.danger,
                  ),
                ),
              ],
            ),
            if (w.cashoutRequests.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Cash Out Requests',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
              const SizedBox(height: 6),
              for (final c in w.cashoutRequests.take(10)) ...[
                Card(
                  child: ListTile(
                    dense: true,
                    title: Text(
                      '${formatPeso(c.amount)} → Net ${formatPeso(c.netAmount)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${c.gcashNumber} • ${c.status.toUpperCase()}',
                    ),
                    trailing: Text(
                      formatDateTimePh(c.createdAt),
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ],
            const SizedBox(height: 12),
            const Text(
              'Cash Flow History',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
            const SizedBox(height: 6),
            if (w.cashFlow.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Wala pang cash flow records.'),
                ),
              )
            else
              for (final f in w.cashFlow.take(25)) ...[
                Card(
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      f.isInflow ? Icons.south_west : Icons.north_east,
                      color: f.isInflow ? AppTheme.primary : AppTheme.danger,
                      size: 18,
                    ),
                    title: Text(
                      f.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${f.type.toUpperCase()} • ${formatDateTimePh(f.createdAt)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Text(
                      '${f.isInflow ? '+' : '-'}${formatPeso(f.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: f.isInflow ? AppTheme.primary : AppTheme.danger,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              sub,
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
