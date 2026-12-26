import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/shifts_models.dart';

class ShiftsRepository {
  ShiftsRepository(this._api);

  final ApiClient _api;

  Future<MyAttendanceState> fetchMyAttendance() async {
    final res =
        await _api.dio.get<Map<String, dynamic>>('/api/vendor/attendance/me');
    return MyAttendanceState.fromJson(res.data ?? const {});
  }

  Future<String> timeIn({String note = ''}) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/attendance/time-in',
      data: {'note': note.trim().isEmpty ? null : note.trim()},
    );
    return (res.data ?? const {})['message']?.toString() ??
        'Naitala ang Time In!';
  }

  Future<String> timeOut({String note = ''}) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/attendance/time-out',
      data: {'note': note.trim().isEmpty ? null : note.trim()},
    );
    return (res.data ?? const {})['message']?.toString() ??
        'Naitala ang Time Out!';
  }

  Future<List<AttendanceRecord>> fetchTeamAttendance() async {
    final res =
        await _api.dio.get<Map<String, dynamic>>('/api/vendor/attendance/team');
    final raw = (res.data ?? const {})['records'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => AttendanceRecord.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<ShiftTodayOverview> fetchMyToday() async {
    final res =
        await _api.dio.get<Map<String, dynamic>>('/api/vendor/shifts/my-today');
    return ShiftTodayOverview.fromJson(res.data ?? const {});
  }

  Future<void> toggleChecklist({
    required String shiftDate,
    required int templateId,
    required bool checked,
    String? note,
  }) async {
    await _api.dio.post(
      '/api/vendor/checklists/toggle',
      data: {
        'shift_date': shiftDate,
        'template_id': templateId,
        'checked': checked ? 1 : 0,
        'note': ?note,
      },
    );
  }

  Future<List<ChecklistTemplateItem>> fetchTemplates() async {
    final res = await _api.dio
        .get<Map<String, dynamic>>('/api/vendor/checklists/templates');
    final raw = (res.data ?? const {})['templates'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => ChecklistTemplateItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> createTemplate({
    required String phase,
    required String title,
    String description = '',
    bool isRequired = true,
  }) async {
    await _api.dio.post(
      '/api/vendor/checklists/templates',
      data: {
        'phase': phase,
        'title': title.trim(),
        'description': description.trim(),
        'is_required': isRequired ? 1 : 0,
      },
    );
  }

  Future<void> deleteTemplate(int id) async {
    await _api.dio.delete('/api/vendor/checklists/templates/$id');
  }
}

final shiftsRepositoryProvider = Provider<ShiftsRepository>((ref) {
  return ShiftsRepository(ref.watch(apiClientProvider));
});

final myAttendanceProvider = FutureProvider<MyAttendanceState>((ref) {
  return ref.watch(shiftsRepositoryProvider).fetchMyAttendance();
});

final myShiftTodayProvider = FutureProvider<ShiftTodayOverview>((ref) {
  return ref.watch(shiftsRepositoryProvider).fetchMyToday();
});

final teamAttendanceProvider = FutureProvider<List<AttendanceRecord>>((ref) {
  return ref.watch(shiftsRepositoryProvider).fetchTeamAttendance();
});

final checklistTemplatesProvider =
    FutureProvider<List<ChecklistTemplateItem>>((ref) {
  return ref.watch(shiftsRepositoryProvider).fetchTemplates();
});
