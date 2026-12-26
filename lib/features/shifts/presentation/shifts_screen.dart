import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/shifts_repository.dart';

enum _ShiftTab { checklist, attendance, tasks }

class ShiftsScreen extends ConsumerStatefulWidget {
  const ShiftsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ShiftsScreen> createState() => _ShiftsScreenState();
}

class _ShiftsScreenState extends ConsumerState<ShiftsScreen> {
  _ShiftTab _tab = _ShiftTab.checklist;
  bool _dutyBusy = false;

  static const _phaseLabels = {
    'before': 'Before Opening',
    'during': 'During Shift',
    'closing': 'Closing',
  };

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _toggleDuty(bool currentlyOnDuty) async {
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(currentlyOnDuty ? 'Mag-Time Out?' : 'Mag-Time In?'),
        content: TextField(
          controller: noteCtrl,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor:
                  currentlyOnDuty ? AppTheme.danger : AppTheme.primary,
            ),
            child: Text(currentlyOnDuty ? 'Time Out' : 'Time In'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _dutyBusy = true);
    try {
      final repo = ref.read(shiftsRepositoryProvider);
      final msg = currentlyOnDuty
          ? await repo.timeOut(note: noteCtrl.text)
          : await repo.timeIn(note: noteCtrl.text);
      ref.invalidate(myAttendanceProvider);
      ref.invalidate(myShiftTodayProvider);
      ref.invalidate(teamAttendanceProvider);
      _toast(msg);
    } catch (e) {
      _toast(extractApiError(e), error: true);
    } finally {
      if (mounted) setState(() => _dutyBusy = false);
    }
  }

  Future<void> _showAddTask() async {
    String phase = 'before';
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Bagong Checklist Task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: phase,
                  decoration: const InputDecoration(labelText: 'Bahagi'),
                  items: [
                    for (final e in _phaseLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => phase = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Task Title *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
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
      ),
    );
    if (ok != true || titleCtrl.text.trim().isEmpty) return;
    try {
      await ref.read(shiftsRepositoryProvider).createTemplate(
            phase: phase,
            title: titleCtrl.text,
            description: descCtrl.text,
          );
      ref.invalidate(checklistTemplatesProvider);
      ref.invalidate(myShiftTodayProvider);
      _toast('Naidagdag ang checklist task.');
    } catch (e) {
      _toast(extractApiError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).session;
    final canManage = session?.canViewSalesAndWallet ?? false;
    final attAsync = ref.watch(myAttendanceProvider);
    final isOnDuty = attAsync.value?.isOnDuty ?? false;

    final tabs = <ButtonSegment<_ShiftTab>>[
      const ButtonSegment(value: _ShiftTab.checklist, label: Text('Checklist')),
      const ButtonSegment(
        value: _ShiftTab.attendance,
        label: Text('Attendance'),
      ),
      if (canManage)
        const ButtonSegment(value: _ShiftTab.tasks, label: Text('Tasks')),
    ];
    final safeTab =
        (!canManage && _tab == _ShiftTab.tasks) ? _ShiftTab.checklist : _tab;

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Card(
            color: isOnDuty ? AppTheme.primaryDark : AppTheme.slateDark,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    isOnDuty ? Icons.verified_user : Icons.schedule,
                    color: Colors.white,
                    size: 30,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isOnDuty ? 'ON DUTY' : 'OFF DUTY',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          isOnDuty
                              ? 'Time In: ${formatTimePh(attAsync.value?.activeSession?.timeIn)}'
                              : 'I-tap para simulan ang shift mo.',
                          style: const TextStyle(
                            color: Color(0xFFE2E8F0),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: _dutyBusy ? null : () => _toggleDuty(isOnDuty),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      backgroundColor:
                          isOnDuty ? AppTheme.danger : AppTheme.primary,
                    ),
                    child: Text(isOnDuty ? 'Time Out' : 'Time In'),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SegmentedButton<_ShiftTab>(
            segments: tabs,
            selected: {safeTab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: switch (safeTab) {
            _ShiftTab.checklist => _buildChecklist(),
            _ShiftTab.attendance => _buildAttendance(canManage),
            _ShiftTab.tasks => _buildTasks(),
          },
        ),
      ],
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Shifts & Checklist')),
      body: body,
    );
  }

  Widget _buildChecklist() {
    final async = ref.watch(myShiftTodayProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myShiftTodayProvider),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(extractApiError(e))),
        data: (ov) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Progress (${ov.date})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${ov.totalDone} / ${ov.totalItems} tapos',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final phase in const ['before', 'during', 'closing']) ...[
              if ((ov.checklists[phase] ?? const []).isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    _phaseLabels[phase] ?? phase,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: AppTheme.slateDark,
                    ),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final item in ov.checklists[phase]!)
                        CheckboxListTile(
                          value: item.checked,
                          title: Text(
                            item.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: item.checked
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: item.description.isNotEmpty
                              ? Text(
                                  item.description,
                                  style: const TextStyle(fontSize: 11.5),
                                )
                              : null,
                          onChanged: (v) async {
                            try {
                              await ref
                                  .read(shiftsRepositoryProvider)
                                  .toggleChecklist(
                                    shiftDate: ov.date,
                                    templateId: item.templateId,
                                    checked: v ?? false,
                                  );
                              ref.invalidate(myShiftTodayProvider);
                            } catch (e) {
                              _toast(extractApiError(e), error: true);
                            }
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAttendance(bool canManage) {
    final meAsync = ref.watch(myAttendanceProvider);
    final teamAsync =
        canManage ? ref.watch(teamAttendanceProvider) : null;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myAttendanceProvider);
        if (canManage) ref.invalidate(teamAttendanceProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
        children: [
          const Text(
            'Aking Attendance (14 araw)',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 6),
          meAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text(extractApiError(e)),
            data: (me) => me.records.isEmpty
                ? const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Wala pang attendance log.'),
                    ),
                  )
                : Column(
                    children: [
                      for (final r in me.records.take(15)) ...[
                        Card(
                          child: ListTile(
                            dense: true,
                            title: Text(
                              r.workDate,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              'In: ${formatTimePh(r.timeIn)} • Out: ${r.isOpen ? 'Active' : formatTimePh(r.timeOut)}',
                            ),
                            trailing: Text(
                              r.isOpen ? 'ON DUTY' : r.durationLabel,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: r.isOpen
                                    ? AppTheme.primary
                                    : AppTheme.slateDark,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ],
                  ),
          ),
          if (canManage && teamAsync != null) ...[
            const SizedBox(height: 12),
            const Text(
              'Team Attendance',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            teamAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text(extractApiError(e)),
              data: (rows) => rows.isEmpty
                  ? const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text('Wala pang team attendance logs.'),
                      ),
                    )
                  : Column(
                      children: [
                        for (final r in rows.take(25)) ...[
                          Card(
                            child: ListTile(
                              dense: true,
                              title: Text(
                                r.staffName.isEmpty ? r.workDate : r.staffName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${r.workDate} • In ${formatTimePh(r.timeIn)} • Out ${r.isOpen ? 'Active' : formatTimePh(r.timeOut)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: Text(
                                r.isOpen ? 'ON' : r.durationLabel,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: r.isOpen
                                      ? AppTheme.primary
                                      : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTasks() {
    final async = ref.watch(checklistTemplatesProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
      children: [
        OutlinedButton.icon(
          onPressed: _showAddTask,
          icon: const Icon(Icons.add),
          label: const Text('Bagong Checklist Task'),
        ),
        const SizedBox(height: 8),
        async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text(extractApiError(e)),
          data: (items) => Column(
            children: [
              for (final t in items) ...[
                Card(
                  child: ListTile(
                    dense: true,
                    title: Text(
                      t.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${_phaseLabels[t.phase] ?? t.phase}'
                      '${t.description.isNotEmpty ? ' • ${t.description}' : ''}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppTheme.danger,
                        size: 19,
                      ),
                      onPressed: () async {
                        try {
                          await ref
                              .read(shiftsRepositoryProvider)
                              .deleteTemplate(t.id);
                          ref.invalidate(checklistTemplatesProvider);
                          ref.invalidate(myShiftTodayProvider);
                          _toast('Nabura ang task.');
                        } catch (e) {
                          _toast(extractApiError(e), error: true);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
