import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  void _toast(BuildContext context, String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _showForm(
    BuildContext context,
    WidgetRef ref, {
    StaffMember? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final passCtrl = TextEditingController();
    String role = existing?.posRole ?? 'staff';
    bool isActive = existing?.isActive ?? true;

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
                  existing == null ? 'Bagong Tauhan' : 'I-edit ang Tauhan',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Buong Pangalan *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  enabled: existing == null,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (Login) *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration:
                      const InputDecoration(labelText: 'Phone (optional)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'staff', child: Text('Staff')),
                    DropdownMenuItem(value: 'manager', child: Text('Manager')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheet(() => role = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: existing == null
                        ? 'Password (min 6 chars) *'
                        : 'Bagong Password (optional)',
                  ),
                ),
                if (existing != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active Account'),
                    value: isActive,
                    onChanged: (v) => setSheet(() => isActive = v),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) {
                      _toast(context, 'Kailangan ang pangalan.', error: true);
                      return;
                    }
                    if (existing == null &&
                        (emailCtrl.text.trim().isEmpty ||
                            passCtrl.text.length < 6)) {
                      _toast(
                        context,
                        'Kailangan ang email at password (min 6 chars).',
                        error: true,
                      );
                      return;
                    }
                    try {
                      final repo = ref.read(staffRepositoryProvider);
                      if (existing == null) {
                        await repo.createStaff(
                          fullName: nameCtrl.text,
                          email: emailCtrl.text,
                          phone: phoneCtrl.text,
                          password: passCtrl.text,
                          posRole: role,
                        );
                      } else {
                        await repo.updateStaff(
                          id: existing.id,
                          fullName: nameCtrl.text,
                          phone: phoneCtrl.text,
                          posRole: role,
                          isActive: isActive,
                          newPassword: passCtrl.text,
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
                  child: Text(existing == null ? 'Idagdag' : 'I-save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(staffListProvider);
      if (context.mounted) {
        _toast(
          context,
          existing == null ? 'Naidagdag ang tauhan!' : 'Na-update ang tauhan!',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(staffListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Account Manager')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(context, ref),
        icon: const Icon(Icons.person_add),
        label: const Text('Bagong Tauhan'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffListProvider),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(extractApiError(e))),
          data: (list) {
            if (list.isEmpty) {
              return const Center(
                child: Text(
                  'Wala pang staff account.',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final s = list[i];
                return Card(
                  child: ListTile(
                    onTap: () => _showForm(context, ref, existing: s),
                    leading: CircleAvatar(
                      backgroundColor: s.isActive
                          ? AppTheme.primary.withValues(alpha: 0.14)
                          : const Color(0xFFE2E8F0),
                      child: Icon(
                        Icons.person,
                        color: s.isActive
                            ? AppTheme.primary
                            : const Color(0xFF64748B),
                      ),
                    ),
                    title: Text(
                      s.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${s.email}\n${s.posRole.toUpperCase()}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    isThreeLine: true,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (s.isActive ? AppTheme.primary : AppTheme.danger)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        s.isActive ? 'ACTIVE' : 'DISABLED',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: s.isActive ? AppTheme.primary : AppTheme.danger,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
