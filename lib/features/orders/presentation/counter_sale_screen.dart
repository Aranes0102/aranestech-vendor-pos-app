import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/pos_prefs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../credit/data/credit_repository.dart';
import '../../credit/domain/credit_models.dart';
import '../../printing/printer_service.dart';
import '../../products/data/products_repository.dart';
import '../../products/domain/product_models.dart';
import '../../products/presentation/product_image.dart';
import '../data/orders_repository.dart';
import '../domain/order_models.dart';
import 'orders_controller.dart';
import 'wifi_voucher_dialog.dart';

class _CartLine {
  _CartLine({
    this.productId,
    required this.name,
    required this.unitPrice,
    this.quantity = 1,
  });

  final int? productId;
  final String name;
  final double unitPrice;
  int quantity;

  double get lineTotal => unitPrice * quantity;

  Map<String, dynamic> toPayload() {
    if (productId != null) {
      return {'product_id': productId, 'quantity': quantity};
    }
    return {'custom_name': name, 'unit_price': unitPrice, 'quantity': quantity};
  }
}

class CounterSaleScreen extends ConsumerStatefulWidget {
  const CounterSaleScreen({super.key});

  @override
  ConsumerState<CounterSaleScreen> createState() => _CounterSaleScreenState();
}

class _CounterSaleScreenState extends ConsumerState<CounterSaleScreen> {
  final List<_CartLine> _cart = [];
  String _search = '';
  int? _catId;

  double get _cartTotal => _cart.fold(0.0, (sum, l) => sum + l.lineTotal);
  int get _cartCount => _cart.fold(0, (sum, l) => sum + l.quantity);

  void _addProduct(PosProduct p) {
    setState(() {
      final idx = _cart.indexWhere((l) => l.productId == p.id);
      if (idx >= 0) {
        _cart[idx].quantity++;
      } else {
        _cart.add(_CartLine(productId: p.id, name: p.name, unitPrice: p.price));
      }
    });
  }

  Future<void> _addCustomItem() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom Item (not on menu)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Item (e.g. Ice, Plastic)',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Price (₱)'),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Qty'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = nameCtrl.text.trim();
    final price = parseDouble(priceCtrl.text, fallback: -1);
    final qty = parseInt(qtyCtrl.text, fallback: 1).clamp(1, 999);
    if (name.isEmpty || price < 0) return;
    setState(() {
      _cart.add(
        _CartLine(productId: null, name: name, unitPrice: price, quantity: qty),
      );
    });
  }

  Future<void> _openCheckout() async {
    if (_cart.isEmpty) return;

    List<CreditAccount> creditAccounts = const [];
    try {
      final overview = await ref.read(creditOverviewProvider.future);
      creditAccounts = overview.accounts;
    } catch (_) {
      creditAccounts = const [];
    }
    if (!mounted) return;

    String paymentMethod = 'cash';
    final cashCtrl = TextEditingController(text: _cartTotal.toStringAsFixed(0));
    final customerCtrl = TextEditingController();
    final creditNewNameCtrl = TextEditingController();
    final creditNewPhoneCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    int? selectedCreditId;
    bool qrConfirmed = true;
    bool markCompleted = true;
    bool submitting = false;

    final result = await showModalBottomSheet<CounterOrderResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final cashAmt = parseDouble(cashCtrl.text);
          final sukli = (cashAmt - _cartTotal);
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Checkout (Counter)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        formatPeso(_cartTotal),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Cart review
                  for (var i = 0; i < _cart.length; i++)
                    Row(
                      children: [
                        ProductThumb(_cart[i].productId, size: 36),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _cart[i].name,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            setSheet(() {
                              if (_cart[i].quantity <= 1) {
                                _cart.removeAt(i);
                              } else {
                                _cart[i].quantity--;
                              }
                            });
                            setState(() {});
                            if (_cart.isEmpty && ctx.mounted) {
                              Navigator.pop(ctx);
                            }
                          },
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 19,
                          ),
                        ),
                        Text(
                          '${_cart[i].quantity}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            setSheet(() => _cart[i].quantity++);
                            setState(() {});
                          },
                          icon: const Icon(Icons.add_circle_outline, size: 19),
                        ),
                        SizedBox(
                          width: 68,
                          child: Text(
                            formatPeso(_cart[i].lineTotal),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  const Divider(height: 18),
                  const Text(
                    'Payment Method',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final pm in const [
                        ('cash', 'Cash'),
                        ('paymongo_qrph', 'QRPH'),
                        ('gcash_qr', 'GCash QR'),
                        ('maya_qr', 'Maya QR'),
                        ('credit', 'Credit'),
                      ])
                        ChoiceChip(
                          label: Text(pm.$2),
                          selected: paymentMethod == pm.$1,
                          onSelected: (_) =>
                              setSheet(() => paymentMethod = pm.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (paymentMethod == 'cash') ...[
                    TextField(
                      controller: cashCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setSheet(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Cash Received (₱)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('Exact'),
                          onPressed: () => setSheet(
                            () => cashCtrl.text = _cartTotal.toStringAsFixed(2),
                          ),
                        ),
                        for (final amt in const [50, 100, 200, 500, 1000])
                          ActionChip(
                            label: Text('₱$amt'),
                            onPressed: () =>
                                setSheet(() => cashCtrl.text = '$amt'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: sukli >= 0
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            sukli >= 0 ? 'CHANGE' : 'SHORT',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: sukli >= 0
                                  ? AppTheme.primaryDark
                                  : AppTheme.danger,
                            ),
                          ),
                          Text(
                            formatPeso(sukli.abs()),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: sukli >= 0
                                  ? AppTheme.primaryDark
                                  : AppTheme.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (paymentMethod == 'gcash_qr' ||
                      paymentMethod == 'maya_qr') ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Payment received and confirmed'),
                      value: qrConfirmed,
                      onChanged: (v) => setSheet(() => qrConfirmed = v),
                    ),
                  ] else if (paymentMethod == 'credit') ...[
                    DropdownButtonFormField<int?>(
                      initialValue: selectedCreditId,
                      decoration: const InputDecoration(
                        labelText: 'Select a Customer',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('+ New Name'),
                        ),
                        for (final a in creditAccounts)
                          DropdownMenuItem(
                            value: a.id,
                            child: Text(
                              '${a.name} (Balance: ${formatPeso(a.balance)})',
                            ),
                          ),
                      ],
                      onChanged: (v) => setSheet(() => selectedCreditId = v),
                    ),
                    if (selectedCreditId == null) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: creditNewNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Customer Name *',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: creditNewPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone (optional)',
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 10),
                  if (paymentMethod != 'credit')
                    TextField(
                      controller: customerCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Customer Name (optional)',
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Already served (complete now)'),
                    subtitle: const Text(
                      'Goes straight to Completed and skips the queue.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: markCompleted,
                    onChanged: (v) => setSheet(() => markCompleted = v),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (paymentMethod == 'cash' &&
                                parseDouble(cashCtrl.text) < _cartTotal) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text('Cash received is not enough.'),
                                  backgroundColor: AppTheme.danger,
                                ),
                              );
                              return;
                            }
                            if (paymentMethod == 'credit' &&
                                selectedCreditId == null &&
                                creditNewNameCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Select or enter a customer name.',
                                  ),
                                  backgroundColor: AppTheme.danger,
                                ),
                              );
                              return;
                            }
                            setSheet(() => submitting = true);
                            try {
                              final res = await ref
                                  .read(ordersRepositoryProvider)
                                  .createCounterOrder(
                                    items: _cart
                                        .map((e) => e.toPayload())
                                        .toList(),
                                    customerName: customerCtrl.text,
                                    notes: notesCtrl.text,
                                    paymentMethod: paymentMethod,
                                    cashReceived: paymentMethod == 'cash'
                                        ? parseDouble(cashCtrl.text)
                                        : null,
                                    creditAccountId: paymentMethod == 'credit'
                                        ? selectedCreditId
                                        : null,
                                    creditName: paymentMethod == 'credit'
                                        ? creditNewNameCtrl.text
                                        : '',
                                    creditPhone: paymentMethod == 'credit'
                                        ? creditNewPhoneCtrl.text
                                        : null,
                                    paymentConfirmed: qrConfirmed,
                                    markCompleted:
                                        paymentMethod == 'paymongo_qrph'
                                        ? false
                                        : markCompleted,
                                  );
                              if (ctx.mounted) Navigator.pop(ctx, res);
                            } catch (e) {
                              setSheet(() => submitting = false);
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
                    child: Text(
                      submitting
                          ? 'Saving...'
                          : 'Save Order (${formatPeso(_cartTotal)})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (result == null || !mounted) return;
    setState(() => _cart.clear());
    ref.invalidate(ordersControllerProvider);
    ref.invalidate(creditOverviewProvider);

    final store = ref.read(authControllerProvider).session?.vendor;
    final prefs = ref.read(posPrefsProvider).value ?? const PosPrefsData();
    if (prefs.autoPrintCounterSale &&
        prefs.hasConfiguredPrinter &&
        store != null) {
      try {
        await ref
            .read(printerServiceProvider)
            .printOrderReceipt(result.order, store);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Auto-print error: ${extractApiError(e)}'),
              backgroundColor: AppTheme.danger,
            ),
          );
        }
      }
    }

    if (!mounted) return;
    await _showSuccessDialog(result);
  }

  Future<void> _showSuccessDialog(CounterOrderResult result) async {
    QrphData? qrph;
    if (result.order.isUnpaidQrph) {
      try {
        qrph = await ref
            .read(ordersRepositoryProvider)
            .createQrph(result.order.id);
      } catch (_) {
        qrph = null;
      }
    }
    if (!mounted) return;
    final store = ref.read(authControllerProvider).session?.vendor;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: AppTheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(result.order.orderNumber)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (result.order.paymentMethod == 'cash' &&
                  result.cashReceived != null) ...[
                const Text(
                  'CHANGE',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                Text(
                  formatPeso(result.changeAmount),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryDark,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                result.message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5),
              ),
              if (qrph != null && qrph.qrPayload.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: 190,
                  height: 190,
                  child: QrImageView(
                    data: qrph.qrPayload,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (store != null)
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await ref
                      .read(printerServiceProvider)
                      .printOrderReceipt(result.order, store);
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Acknowledgement Receipt sent!'),
                      ),
                    );
                  }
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
              icon: const Icon(Icons.print, size: 17),
              label: const Text('Print Receipt'),
            ),
          if (result.order.orderStatus != 'cancelled')
            OutlinedButton.icon(
              onPressed: () => showWifiVoucherDialog(ctx, ref, result.order),
              icon: const Icon(Icons.wifi, size: 17),
              label: const Text('Wi-Fi Voucher'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catsAsync = ref.watch(categoriesListProvider);
    final prodsAsync = ref.watch(productsListProvider);
    final cats = catsAsync.value ?? const <PosCategory>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Order (Counter)'),
        actions: [
          TextButton.icon(
            onPressed: _addCustomItem,
            icon: const Icon(Icons.add_box_outlined, size: 18),
            label: const Text('Custom Item'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              onChanged: (v) =>
                  setState(() => _search = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Search items...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: _catId == null,
                    onSelected: (_) => setState(() => _catId = null),
                  ),
                ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(c.name),
                      selected: _catId == c.id,
                      onSelected: (_) => setState(() => _catId = c.id),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: prodsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(extractApiError(e))),
              data: (products) {
                final available = products.where((p) {
                  if (!p.isAvailable) return false;
                  if (_catId != null && p.categoryId != _catId) return false;
                  if (_search.isNotEmpty &&
                      !p.name.toLowerCase().contains(_search)) {
                    return false;
                  }
                  return true;
                }).toList();
                if (available.isEmpty) {
                  return const Center(
                    child: Text('No products available.'),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.86,
                  ),
                  itemCount: available.length,
                  itemBuilder: (ctx, i) {
                    final p = available[i];
                    final inCart = _cart
                        .where((l) => l.productId == p.id)
                        .fold<int>(0, (s, l) => s + l.quantity);
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: inCart > 0
                              ? AppTheme.primary
                              : AppTheme.cardBorder,
                          width: inCart > 0 ? 1.8 : 1,
                        ),
                      ),
                      child: InkWell(
                        onTap: () => _addProduct(p),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: ProductImage(p.imageUrl)),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                      if (inCart > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            '$inCart',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  Text(
                                    formatPeso(p.price),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppTheme.cardBorder)),
                ),
                child: FilledButton(
                  onPressed: _openCheckout,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Checkout ($_cartCount items)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        formatPeso(_cartTotal),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
