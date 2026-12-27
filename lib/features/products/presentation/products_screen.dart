import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../data/products_repository.dart';
import '../domain/product_models.dart';
import 'product_image.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _search = '';
  int? _selectedCategoryId;

  void _refresh() {
    ref.invalidate(categoriesListProvider);
    ref.invalidate(productsListProvider);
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

  Future<void> _showAddCategory() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bagong Category'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Pangalan ng Category'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Idagdag'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await ref.read(productsRepositoryProvider).createCategory(name);
      _refresh();
      _toast('Naidagdag ang category "$name".');
    } catch (e) {
      _toast(extractApiError(e), error: true);
    }
  }

  Future<void> _showProductForm(
    List<PosCategory> categories, {
    PosProduct? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(2) : '',
    );
    final unitCtrl = TextEditingController(text: existing?.unitLabel ?? 'pc');
    final stockCtrl = TextEditingController(
      text: (existing?.stockQuantity ?? 100).toString(),
    );
    int? catId = existing?.categoryId;
    bool trackStock = existing?.trackStock ?? true;
    bool isAvailable = existing?.isAvailable ?? true;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            4,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Bagong Produkto' : 'I-edit ang Produkto',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Pangalan'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: catId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Walang Category'),
                    ),
                    for (final c in categories)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setSheetState(() => catId = v),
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
                        decoration: const InputDecoration(
                          labelText: 'Presyo (₱)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Unit (pc, cup, pack)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: stockCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Stock Quantity',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Track Stock'),
                  value: trackStock,
                  onChanged: (v) => setSheetState(() => trackStock = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available sa Menu'),
                  value: isAvailable,
                  onChanged: (v) => setSheetState(() => isAvailable = v),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final price = parseDouble(priceCtrl.text, fallback: -1);
                    if (name.isEmpty || price < 0) {
                      _toast(
                        'Ilagay ang tamang pangalan at presyo.',
                        error: true,
                      );
                      return;
                    }
                    try {
                      final repo = ref.read(productsRepositoryProvider);
                      if (existing == null) {
                        await repo.createProduct(
                          categoryId: catId,
                          name: name,
                          price: price,
                          unitLabel: unitCtrl.text,
                          stockQuantity: parseInt(
                            stockCtrl.text,
                            fallback: 100,
                          ),
                          trackStock: trackStock,
                          isAvailable: isAvailable,
                        );
                      } else {
                        await repo.updateProduct(
                          existing.copyWith(
                            categoryId: catId,
                            name: name,
                            price: price,
                            unitLabel: unitCtrl.text.trim().isEmpty
                                ? 'pc'
                                : unitCtrl.text.trim(),
                            stockQuantity: parseInt(
                              stockCtrl.text,
                              fallback: existing.stockQuantity,
                            ),
                            trackStock: trackStock,
                            isAvailable: isAvailable,
                          ),
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } catch (e) {
                      _toast(extractApiError(e), error: true);
                    }
                  },
                  child: Text(existing == null ? 'Idagdag' : 'I-save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      _refresh();
      _toast(
        existing == null
            ? 'Naidagdag ang produkto.'
            : 'Na-update ang produkto.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final catsAsync = ref.watch(categoriesListProvider);
    final prodsAsync = ref.watch(productsListProvider);
    final categories = catsAsync.value ?? const <PosCategory>[];

    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) =>
                        setState(() => _search = v.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      hintText: 'Maghanap ng produkto...',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _showAddCategory,
                  tooltip: 'Bagong Category',
                  icon: const Icon(Icons.create_new_folder_outlined),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: () => _showProductForm(categories),
                  tooltip: 'Bagong Produkto',
                  icon: const Icon(Icons.add),
                ),
              ],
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
                    label: const Text('Lahat'),
                    selected: _selectedCategoryId == null,
                    onSelected: (_) =>
                        setState(() => _selectedCategoryId = null),
                  ),
                ),
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(c.name),
                      selected: _selectedCategoryId == c.id,
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = c.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: prodsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(extractApiError(e), textAlign: TextAlign.center),
                ),
              ),
              data: (products) {
                final filtered = products.where((p) {
                  if (_selectedCategoryId != null &&
                      p.categoryId != _selectedCategoryId) {
                    return false;
                  }
                  if (_search.isNotEmpty &&
                      !p.name.toLowerCase().contains(_search)) {
                    return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text(
                      'Walang nahanap na produkto.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final p = filtered[i];
                    return Card(
                      child: ListTile(
                        onTap: () => _showProductForm(categories, existing: p),
                        contentPadding: const EdgeInsets.only(
                          left: 10,
                          right: 2,
                        ),
                        horizontalTitleGap: 10,
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox.square(
                            dimension: 44,
                            child: ProductImage(p.imageUrl, cacheWidth: 160),
                          ),
                        ),
                        title: Text(
                          p.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            decoration: p.isAvailable
                                ? null
                                : TextDecoration.lineThrough,
                          ),
                        ),
                        subtitle: Text(
                          '${formatPeso(p.price)} / ${p.unitLabel}'
                          '${p.categoryName.isNotEmpty ? ' • ${p.categoryName}' : ''}'
                          '${p.trackStock ? ' • Stock: ${p.stockQuantity}' : ''}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: p.isAvailable,
                              onChanged: (val) async {
                                try {
                                  await ref
                                      .read(productsRepositoryProvider)
                                      .updateProduct(
                                        p.copyWith(isAvailable: val),
                                      );
                                  _refresh();
                                } catch (e) {
                                  _toast(extractApiError(e), error: true);
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppTheme.danger,
                                size: 20,
                              ),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: const Text('Burahin ang produkto?'),
                                    content: Text(
                                      'Sigurado ka bang buburahin si "${p.name}"?',
                                    ),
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
                                        .read(productsRepositoryProvider)
                                        .deleteProduct(p.id);
                                    _refresh();
                                    _toast('Nabura ang "${p.name}".');
                                  } catch (e) {
                                    _toast(extractApiError(e), error: true);
                                  }
                                }
                              },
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
    );
  }
}
