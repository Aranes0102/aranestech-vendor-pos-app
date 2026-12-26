import '../../../core/utils/json_parsers.dart';

class PosUser {
  const PosUser({
    required this.id,
    required this.role,
    required this.fullName,
    required this.email,
    required this.status,
    required this.posRole,
    required this.isOwner,
  });

  final int id;
  final String role;
  final String fullName;
  final String email;
  final String status;
  final String posRole; // 'admin' | 'manager' | 'staff'
  final bool isOwner;

  String get roleLabel => switch (posRole) {
        'admin' => isOwner ? 'Owner' : 'Admin',
        'manager' => 'Manager',
        _ => 'Staff',
      };

  factory PosUser.fromJson(Map<String, dynamic> json) {
    final posRoleRaw = (json['pos_role'] ?? 'staff').toString().toLowerCase();
    final safePosRole =
        (posRoleRaw == 'admin' || posRoleRaw == 'manager' || posRoleRaw == 'staff')
            ? posRoleRaw
            : 'staff';
    return PosUser(
      id: parseInt(json['id']),
      role: (json['role'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      posRole: safePosRole,
      isOwner: parseBool(json['is_owner']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'full_name': fullName,
        'email': email,
        'status': status,
        'pos_role': posRole,
        'is_owner': isOwner,
      };
}

class VendorStore {
  const VendorStore({
    required this.id,
    required this.storeName,
    required this.storeSlug,
    this.contactPhone = '',
    this.address = '',
    this.deliveryFee = 0.0,
    this.cashoutAccountName = '',
    this.cashoutGcashNumber = '',
    this.cashoutEmail = '',
  });

  final int id;
  final String storeName;
  final String storeSlug;
  final String contactPhone;
  final String address;
  final double deliveryFee;
  final String cashoutAccountName;
  final String cashoutGcashNumber;
  final String cashoutEmail;

  factory VendorStore.fromJson(Map<String, dynamic> json) {
    return VendorStore(
      id: parseInt(json['id']),
      storeName: (json['store_name'] ?? 'AranesTech Store').toString(),
      storeSlug: (json['store_slug'] ?? '').toString(),
      contactPhone: (json['contact_phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      deliveryFee: parseDouble(json['delivery_fee']),
      cashoutAccountName: (json['cashout_account_name'] ?? '').toString(),
      cashoutGcashNumber: (json['cashout_gcash_number'] ?? '').toString(),
      cashoutEmail: (json['cashout_email'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_name': storeName,
        'store_slug': storeSlug,
        'contact_phone': contactPhone,
        'address': address,
        'delivery_fee': deliveryFee,
        'cashout_account_name': cashoutAccountName,
        'cashout_gcash_number': cashoutGcashNumber,
        'cashout_email': cashoutEmail,
      };
}

class VendorSession {
  const VendorSession({
    required this.user,
    required this.vendor,
  });

  final PosUser user;
  final VendorStore vendor;

  bool get canViewSalesAndWallet => user.posRole != 'staff';
  bool get canManageProducts => user.posRole != 'staff';

  factory VendorSession.fromJson(Map<String, dynamic> json) {
    return VendorSession(
      user: PosUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      vendor: VendorStore.fromJson(Map<String, dynamic>.from(json['vendor'] as Map)),
    );
  }

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'vendor': vendor.toJson(),
      };
}
