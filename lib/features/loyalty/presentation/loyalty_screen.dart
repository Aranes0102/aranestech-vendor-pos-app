import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../data/loyalty_repository.dart';
import '../domain/loyalty_models.dart';

enum _LoyaltyTab { customers, transactions }

class LoyaltyScreen extends ConsumerStatefulWidget {
  const LoyaltyScreen({super.key});

  @override
  ConsumerState<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends ConsumerState<LoyaltyScreen> {
  _LoyaltyTab _tab = _LoyaltyTab.customers;
  bool _testingWifi = false;
  WifiTestResult? _wifiResult;

  Future<void> _testWifi() async {
    setState(() {
      _testingWifi = true;
      _wifiResult = null;
    });
    try {
      final res = await ref.read(loyaltyRepositoryProvider).testWifiLink();
      if (mounted) setState(() => _wifiResult = res);
    } catch (e) {
      if (mounted) {
        setState(
          () => _wifiResult =
              WifiTestResult(ok: false, message: extractApiError(e)),
        );
      }
    } finally {
      if (mounted) setState(() => _testingWifi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(loyaltyOverviewProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Loyalty & Wi-Fi Vouchers')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(loyaltyOverviewProvider),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              color: AppTheme.slateDark,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.wifi, color: Colors.white),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'PisoWiFi Router Connection',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        FilledButton(
                          onPressed: _testingWifi ? null : _testWifi,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                          ),
                          child: Text(_testingWifi ? 'Testing...' : 'Test Link'),
                        ),
                      ],
                    ),
                    if (_wifiResult != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _wifiResult!.ok
                              ? const Color(0xFF064E3B)
                              : const Color(0xFF7F1D1D),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _wifiResult!.message.isEmpty
                              ? (_wifiResult!.ok
                                  ? 'Connected ang PisoWiFi router!'
                                  : 'Hindi maka-connect sa router.')
                              : _wifiResult!.message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<_LoyaltyTab>(
              segments: const [
                ButtonSegment(
                  value: _LoyaltyTab.customers,
                  label: Text('Mga Suki (Points)'),
                ),
                ButtonSegment(
                  value: _LoyaltyTab.transactions,
                  label: Text('Transactions'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 10),
            async.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text(extractApiError(e)),
              data: (ov) {
                if (_tab == _LoyaltyTab.customers) {
                  if (ov.customers.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Text('Wala pang loyalty customers.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final c in ov.customers) ...[
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppTheme.amber.withValues(alpha: 0.14),
                              child: const Icon(
                                Icons.stars,
                                color: AppTheme.amber,
                              ),
                            ),
                            title: Text(
                              c.customerName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${c.phone.isEmpty ? 'No phone' : c.phone}'
                              '${c.macAddress.isNotEmpty ? ' • ${c.macAddress}' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text(
                              '${c.pointsBalance} pts',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  );
                }
                if (ov.transactions.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Wala pang loyalty transactions.'),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final t in ov.transactions) ...[
                      Card(
                        child: ListTile(
                          dense: true,
                          title: Text(
                            t.customerName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${t.description.isEmpty ? t.type : t.description}'
                            '\n${formatDateTimePh(t.createdAt)}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: Text(
                            '${t.points >= 0 ? '+' : ''}${t.points} pts',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: t.points >= 0
                                  ? AppTheme.primary
                                  : AppTheme.danger,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
