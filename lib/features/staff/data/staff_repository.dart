import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/staff_models.dart';

class StaffRepository {
  StaffRepository(this._api);

  final ApiClient _api;

  Future<List<StaffMember>> fetchStaff() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/vendor/staff');
    final raw = (res.data ?? const {})['staff'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => StaffMember.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> createStaff({
    required String fullName,
    required String email,
    String phone = '',
    required String password,
    required String posRole,
  }) async {
    await _api.dio.post(
      '/api/vendor/staff',
      data: {
        'full_name': fullName.trim(),
        'email': email.trim(),
        'phone': phone.trim().isEmpty ? null : phone.trim(),
        'password': password,
        'pos_role': posRole,
      },
    );
  }

  Future<void> updateStaff({
    required int id,
    required String fullName,
    String phone = '',
    required String posRole,
    required bool isActive,
    String? newPassword,
  }) async {
    final body = <String, dynamic>{
      'full_name': fullName.trim(),
      'phone': phone.trim(),
      'pos_role': posRole,
      'status': isActive ? 'active' : 'disabled',
    };
    if (newPassword != null && newPassword.isNotEmpty) {
      body['password'] = newPassword;
    }
    await _api.dio.patch('/api/vendor/staff/$id', data: body);
  }
}

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  return StaffRepository(ref.watch(apiClientProvider));
});

final staffListProvider = FutureProvider<List<StaffMember>>((ref) {
  return ref.watch(staffRepositoryProvider).fetchStaff();
});
