import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../inventory/data/inventory_repository.dart';

class MoreHubScreen extends ConsumerWidget {
  const MoreHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    final isAdmin = session?.user.posRole == 'admin';
    final invAlert = ref.watch(inventoryOverviewProvider).value?.alertCount ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
      children: [
        const _SectionLabel('Operations'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.warehouse_outlined,
                  color: AppTheme.primary,
                ),
                title: const Text(
                  'Inventory & Stock',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Stock in/out, supplies, at history'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (invAlert > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.danger,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$invAlert',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => context.push('/inventory'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.receipt_outlined,
                  color: AppTheme.danger,
                ),
                title: const Text(
                  'Gastos (Expenses)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Itala ang gastos para tama ang Net Income'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/expenses'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.fact_check_outlined,
                  color: AppTheme.accent,
                ),
                title: const Text(
                  'Shifts & Checklist',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Duty log, daily checklist, at team attendance'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/shifts'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _SectionLabel('Customer & Store'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.card_giftcard_outlined,
                  color: AppTheme.amber,
                ),
                title: const Text(
                  'Loyalty & Wi-Fi Vouchers',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Suki points at PisoWiFi router link test'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/loyalty'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.qr_code_2,
                  color: AppTheme.primaryDark,
                ),
                title: const Text(
                  'Store Settings & QR Tarpaulin',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Open/Close, delivery fee, at store QR code'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/store-settings'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _SectionLabel('Team & Hardware'),
        Card(
          child: Column(
            children: [
              if (isAdmin) ...[
                ListTile(
                  leading: const Icon(
                    Icons.manage_accounts_outlined,
                    color: AppTheme.slateDark,
                  ),
                  title: const Text(
                    'Account Manager (Staff)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Magdagdag o mag-edit ng staff/manager'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/staff'),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                leading: const Icon(
                  Icons.print_outlined,
                  color: AppTheme.primary,
                ),
                title: const Text(
                  'Printers & POS Settings',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('PT-210 / Fun Print, receipt template, Sign Out'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/printers'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: Color(0xFF475569),
        ),
      ),
    );
  }
}
