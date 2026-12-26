import '../../../core/utils/json_parsers.dart';

class StaffMember {
  const StaffMember({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone = '',
    required this.status,
    required this.posRole,
    this.createdAt,
  });

  final int id;
  final String fullName;
  final String email;
  final String phone;
  final String status; // 'active' | 'disabled'
  final String posRole; // 'admin' | 'manager' | 'staff'
  final DateTime? createdAt;

  bool get isActive => status == 'active';

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    return StaffMember(
      id: parseInt(json['id']),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      posRole: (json['pos_role'] ?? 'staff').toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}
