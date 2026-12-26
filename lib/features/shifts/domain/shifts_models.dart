import '../../../core/utils/json_parsers.dart';

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.workDate,
    this.timeIn,
    this.timeOut,
    this.status = 'open',
    this.workedMinutes = 0,
    this.staffName = '',
    this.note = '',
  });

  final int id;
  final String workDate;
  final DateTime? timeIn;
  final DateTime? timeOut;
  final String status;
  final int workedMinutes;
  final String staffName;
  final String note;

  bool get isOpen => timeOut == null;

  String get durationLabel {
    final h = workedMinutes ~/ 60;
    final m = workedMinutes % 60;
    if (h == 0) return '${m}m';
    return '${h}h ${m}m';
  }

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['work_date'] ?? '').toString();
    return AttendanceRecord(
      id: parseInt(json['id']),
      workDate: rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate,
      timeIn: parseDateTime(json['time_in']),
      timeOut: parseDateTime(json['time_out']),
      status: (json['status'] ?? (json['time_out'] == null ? 'open' : 'closed'))
          .toString(),
      workedMinutes: parseInt(json['worked_minutes'] ?? json['minutes_worked']),
      staffName: (json['staff_name'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
    );
  }
}

class MyAttendanceState {
  const MyAttendanceState({
    required this.today,
    this.activeSession,
    this.records = const [],
  });

  final String today;
  final AttendanceRecord? activeSession;
  final List<AttendanceRecord> records;

  bool get isOnDuty => activeSession != null;

  factory MyAttendanceState.fromJson(Map<String, dynamic> json) {
    final recs = <AttendanceRecord>[];
    if (json['records'] is List) {
      for (final e in json['records'] as List) {
        if (e is Map) {
          recs.add(AttendanceRecord.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return MyAttendanceState(
      today: (json['today'] ?? '').toString(),
      activeSession: json['active_session'] is Map
          ? AttendanceRecord.fromJson(
              Map<String, dynamic>.from(json['active_session'] as Map),
            )
          : null,
      records: recs,
    );
  }
}

class ChecklistItem {
  const ChecklistItem({
    required this.templateId,
    required this.phase,
    required this.title,
    this.description = '',
    this.isRequired = true,
    this.checked = false,
    this.note = '',
  });

  final int templateId;
  final String phase; // 'before' | 'during' | 'closing'
  final String title;
  final String description;
  final bool isRequired;
  final bool checked;
  final String note;

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      templateId: parseInt(json['template_id'] ?? json['id']),
      phase: (json['phase'] ?? 'before').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      isRequired: parseBool(json['is_required'], fallback: true),
      checked: parseBool(json['checked']),
      note: (json['note'] ?? '').toString(),
    );
  }
}

class ChecklistTemplateItem {
  const ChecklistTemplateItem({
    required this.id,
    required this.phase,
    required this.title,
    this.description = '',
    this.isRequired = true,
  });

  final int id;
  final String phase;
  final String title;
  final String description;
  final bool isRequired;

  factory ChecklistTemplateItem.fromJson(Map<String, dynamic> json) {
    return ChecklistTemplateItem(
      id: parseInt(json['id']),
      phase: (json['phase'] ?? 'before').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      isRequired: parseBool(json['is_required'], fallback: true),
    );
  }
}

class ShiftTodayOverview {
  const ShiftTodayOverview({
    required this.date,
    required this.nowTime,
    this.duePhase = '',
    required this.checklists,
    required this.totalDone,
    required this.totalItems,
    required this.onDuty,
  });

  final String date;
  final String nowTime;
  final String duePhase;
  final Map<String, List<ChecklistItem>> checklists;
  final int totalDone;
  final int totalItems;
  final bool onDuty;

  factory ShiftTodayOverview.fromJson(Map<String, dynamic> json) {
    final map = <String, List<ChecklistItem>>{
      'before': [],
      'during': [],
      'closing': [],
    };
    if (json['checklists'] is Map) {
      final rawMap = Map<String, dynamic>.from(json['checklists'] as Map);
      for (final phase in const ['before', 'during', 'closing']) {
        final list = rawMap[phase];
        if (list is List) {
          map[phase] = list
              .whereType<Map>()
              .map((e) => ChecklistItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      }
    }
    final summary = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : const <String, dynamic>{};
    return ShiftTodayOverview(
      date: (json['date'] ?? '').toString(),
      nowTime: (json['now_time'] ?? '').toString(),
      duePhase: (json['due_phase'] ?? '').toString(),
      checklists: map,
      totalDone: parseInt(summary['total_done']),
      totalItems: parseInt(summary['total_items']),
      onDuty: json['attendance'] != null,
    );
  }
}
