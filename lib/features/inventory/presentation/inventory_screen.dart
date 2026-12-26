import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../expenses/data/expenses_repository.dart';
import '../../products/data/products_repository.dart';
import '../../sales_wallet/data/sales_wallet_repository.dart';
import '../data/inventory_repository.dart';
import '../domain/inventory_models.dart';

enum _InvTab { products, supplies, history }

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  _InvTab _tab = _InvTab.products;
  StreamSubscription<PosSocketEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(socketServiceProvider).eventStream.listen((e) {
      if (e.name == 'inventory:updated' && mounted) {
        ref.invalidate(inventoryOverviewProvider);
        ref.invalidate(inventoryMovementsProvider);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  String _fmtQty(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  Widget _statusBadge(String status) {
    final (label, color) = switch (status) {
      'out' => ('OUT', AppTheme.danger),
      'low' => ('LOW', AppTheme.amber),
      'untracked' => ('OFF', const Color(0xFF64748B)),
      _ => ('OK', AppTheme.primary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Future<void> _showAdjustSheet({
    required String itemType,
    required int itemId,
    required String itemName,
    required double currentStock,
    required String unitLabel,
    required bool canManage,
    double? defaultCost,
  }) async {
    final types = canManage
        ? [
            ('restock', 'Restock (+)'),
            if (itemType == 'supply') ('supply_out', 'Supplies Out (-)'),
            ('wastage', 'Wastage (-)'),
            ('physical_count', 'Physical Count'),
            ('manual_adjust', 'Manual Adjust'),
          ]
        : [
            if (itemType == 'supply') ('supply_out', 'Supplies Out (-)'),
            ('wastage', 'Wastage (-)'),
            ('physical_count', 'Physical Count'),
          ];
    String selectedType = types.first.$1;
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController(
      text: (defaultCost ?? 0) > 0 ? defaultCost!.toStringAsFixed(2) : '',
    );
    final reasonCtrl = TextEditingController();
    bool recordExpense = false;
    bool busy = false;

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
                  itemName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Current Stock: ${_fmtQty(currentStock)} $unitLabel',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Action'),
                  items: [
                    for (final t in types)
                      DropdownMenuItem(value: t.$1, child: Text(t.$2)),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheet(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: selectedType == 'physical_count'
                        ? 'Aktwal na Bilang ($unitLabel)'
                        : (selectedType == 'manual_adjust'
                            ? 'Delta (+dagdag / -bawas)'
                            : 'Quantity ($unitLabel)'),
                  ),
                ),
                if (canManage && selectedType == 'restock') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: costCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Unit Cost (optional ₱)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Itala rin sa Gastos'),
                    subtitle: const Text(
                      'Kusang magdaragdag sa Expenses / Net Income.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: recordExpense,
                    onChanged: (v) => setSheet(() => recordExpense = v),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    labelText: (selectedType == 'wastage' ||
                            selectedType == 'manual_adjust')
                        ? 'Dahilan *'
                        : 'Dahilan / Note (optional)',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final val = parseDouble(qtyCtrl.text, fallback: double.nan);
                          if (!val.isFinite) {
                            _toast('Ilagay ang tamang quantity.', error: true);
                            return;
                          }
                          if ((selectedType == 'wastage' ||
                                  selectedType == 'manual_adjust') &&
                              reasonCtrl.text.trim().isEmpty) {
                            _toast('Maglagay ng dahilan.', error: true);
                            return;
                          }
                          setSheet(() => busy = true);
                          try {
                            final msg = await ref
                                .read(inventoryRepositoryProvider)
                                .adjustStock(
                                  itemType: itemType,
                                  itemId: itemId,
                                  movementType: selectedType,
                                  quantity: selectedType == 'physical_count'
                                      ? null
                                      : val,
                                  actualCount: selectedType == 'physical_count'
                                      ? val
                                      : null,
                                  unitCost: canManage && costCtrl.text.trim().isNotEmpty
                                      ? parseDouble(costCtrl.text)
                                      : null,
                                  reason: reasonCtrl.text,
                                  recordExpense: recordExpense,
                                );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                            _toast(msg);
                          } catch (e) {
                            setSheet(() => busy = false);
                            _toast(extractApiError(e), error: true);
                          }
                        },
                  child: Text(busy ? 'Sine-save...' : 'I-save ang Stock'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(inventoryOverviewProvider);
      ref.invalidate(inventoryMovementsProvider);
      ref.invalidate(productsListProvider);
      if (recordExpense) {
        ref.invalidate(expensesProvider);
        ref.invalidate(vendorAnalyticsProvider);
      }
    }
  }

  Future<void> _showAddSupply(List<String> categories) async {
    final nameCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'pc');
    final qtyCtrl = TextEditingController(text: '0');
    final lowCtrl = TextEditingController(text: '5');
    final costCtrl = TextEditingController();
    String cat = categories.isNotEmpty ? categories.first : 'General';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Bagong Supply Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Pangalan *'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => cat = v);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Stock'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Unit (kg, pack)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: lowCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Low Alert'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Cost (₱)'),
                      ),
                    ),
                  ],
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
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    try {
      await ref.read(inventoryRepositoryProvider).createSupply(
            name: nameCtrl.text,
            category: cat,
            unitLabel: unitCtrl.text,
            stockQuantity: parseDouble(qtyCtrl.text),
            lowStockThreshold: parseDouble(lowCtrl.text, fallback: 5),
            costPrice: parseDouble(costCtrl.text),
          );
      ref.invalidate(inventoryOverviewProvider);
      _toast('Naidagdag ang supply "${nameCtrl.text.trim()}".');
    } catch (e) {
      _toast(extractApiError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(inventoryOverviewProvider);

    final body = overviewAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(extractApiError(e), textAlign: TextAlign.center),
        ),
      ),
      data: (ov) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(inventoryOverviewProvider);
          ref.invalidate(inventoryMovementsProvider);
        },
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Card(
                color: AppTheme.slateDark,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _InvStat(
                          label: 'Alerts',
                          value: '${ov.alertCount}',
                          color: ov.alertCount > 0
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFF6EE7B7),
                        ),
                      ),
                      Expanded(
                        child: _InvStat(
                          label: 'Products',
                          value: '${ov.trackedProducts}',
                          color: Colors.white,
                        ),
                      ),
                      Expanded(
                        child: _InvStat(
                          label: 'Supplies',
                          value: '${ov.activeSupplies}',
                          color: Colors.white,
                        ),
                      ),
                      if (ov.canManage && ov.totalStockValue != null)
                        Expanded(
                          flex: 2,
                          child: _InvStat(
                            label: 'Stock Value',
                            value: formatPeso(ov.totalStockValue!),
                            color: const Color(0xFF6EE7B7),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SegmentedButton<_InvTab>(
                segments: const [
                  ButtonSegment(value: _InvTab.products, label: Text('Products')),
                  ButtonSegment(value: _InvTab.supplies, label: Text('Supplies')),
                  ButtonSegment(value: _InvTab.history, label: Text('History')),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: switch (_tab) {
                _InvTab.products => _buildProducts(ov),
                _InvTab.supplies => _buildSupplies(ov),
                _InvTab.history => _buildHistory(),
              },
            ),
          ],
        ),
      ),
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory & Stock')),
      body: body,
    );
  }

  Widget _buildProducts(InventoryOverview ov) {
    if (ov.products.isEmpty) {
      return const Center(child: Text('Walang produkto pa.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
      itemCount: ov.products.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final p = ov.products[i];
        return Card(
          child: ListTile(
            onTap: p.trackStock
                ? () => _showAdjustSheet(
                      itemType: 'product',
                      itemId: p.id,
                      itemName: p.name,
                      currentStock: p.stockQuantity,
                      unitLabel: p.unitLabel,
                      canManage: ov.canManage,
                      defaultCost: p.costPrice,
                    )
                : null,
            title: Text(
              p.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${p.categoryName} • ${formatPeso(p.price)}'
              '${p.trackStock ? ' • Alert ≤ ${_fmtQty(p.lowStockThreshold)}' : ' • Untracked'}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  p.trackStock ? '${_fmtQty(p.stockQuantity)} ${p.unitLabel}' : '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                _statusBadge(p.stockStatus),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSupplies(InventoryOverview ov) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
      children: [
        if (ov.canManage) ...[
          OutlinedButton.icon(
            onPressed: () => _showAddSupply(ov.supplyCategories),
            icon: const Icon(Icons.add),
            label: const Text('Bagong Supply Item'),
          ),
          const SizedBox(height: 8),
        ],
        if (ov.supplies.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Walang supply items pa.')),
          )
        else
          for (final s in ov.supplies) ...[
            Card(
              child: ListTile(
                onTap: () => _showAdjustSheet(
                  itemType: 'supply',
                  itemId: s.id,
                  itemName: s.name,
                  currentStock: s.stockQuantity,
                  unitLabel: s.unitLabel,
                  canManage: ov.canManage,
                  defaultCost: s.costPrice,
                ),
                title: Text(
                  s.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${s.category} • Alert ≤ ${_fmtQty(s.lowStockThreshold)}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${_fmtQty(s.stockQuantity)} ${s.unitLabel}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        _statusBadge(s.stockStatus),
                      ],
                    ),
                    if (ov.canManage)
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
                              title: const Text('Burahin ang supply?'),
                              content: Text('Burahin si "${s.name}"?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(dCtx, true),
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
                                  .read(inventoryRepositoryProvider)
                                  .deleteSupply(s.id);
                              ref.invalidate(inventoryOverviewProvider);
                              _toast('Nabura ang "${s.name}".');
                            } catch (e) {
                              _toast(extractApiError(e), error: true);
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
    );
  }

  Widget _buildHistory() {
    final async = ref.watch(inventoryMovementsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(extractApiError(e))),
      data: (list) {
        if (list.isEmpty) {
          return const Center(child: Text('Wala pang stock movements.'));
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (ctx, i) {
            final m = list[i];
            final pos = m.quantityDelta >= 0;
            return Card(
              child: ListTile(
                dense: true,
                title: Text(
                  '${m.itemName} • ${m.movementType.toUpperCase()}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${_fmtQty(m.stockBefore)} → ${_fmtQty(m.stockAfter)} ${m.unitLabel}'
                  '${m.reason.isNotEmpty ? ' • ${m.reason}' : ''}'
                  '\n${m.manilaTime}${m.actorName.isNotEmpty ? ' • ${m.actorName}' : ''}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Text(
                  '${pos ? '+' : ''}${_fmtQty(m.quantityDelta)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: pos ? AppTheme.primary : AppTheme.danger,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _InvStat extends StatelessWidget {
  const _InvStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
