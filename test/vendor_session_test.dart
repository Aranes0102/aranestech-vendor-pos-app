import 'package:aranestech_vendor_pos/core/storage/token_storage.dart';
import 'package:aranestech_vendor_pos/features/auth/domain/vendor_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('role capabilities distinguish owner/manager from staff', () {
    const store = VendorStore(id: 2, storeName: 'Cafe', storeSlug: 'cafe');
    const admin = VendorSession(
      user: PosUser(
        id: 1,
        role: 'vendor',
        fullName: 'Owner',
        email: 'o@a.com',
        status: 'active',
        posRole: 'admin',
        isOwner: true,
      ),
      vendor: store,
    );
    const manager = VendorSession(
      user: PosUser(
        id: 2,
        role: 'vendor',
        fullName: 'Mgr',
        email: 'm@a.com',
        status: 'active',
        posRole: 'manager',
        isOwner: false,
      ),
      vendor: store,
    );
    const staff = VendorSession(
      user: PosUser(
        id: 3,
        role: 'vendor',
        fullName: 'Staff',
        email: 's@a.com',
        status: 'active',
        posRole: 'staff',
        isOwner: false,
      ),
      vendor: store,
    );

    expect(admin.canViewSalesAndWallet, isTrue);
    expect(admin.canManageProducts, isTrue);
    expect(manager.canViewSalesAndWallet, isTrue);
    expect(manager.canManageProducts, isTrue);
    expect(staff.canViewSalesAndWallet, isFalse);
    expect(staff.canManageProducts, isFalse);
  });

  test('SessionCache round-trips VendorSession', () async {
    SharedPreferences.setMockInitialValues({});
    final cache = SessionCache();
    final session = VendorSession(
      user: const PosUser(
        id: 10,
        role: 'vendor',
        fullName: 'Maria',
        email: 'maria@shop.com',
        status: 'active',
        posRole: 'staff',
        isOwner: false,
      ),
      vendor: const VendorStore(
        id: 5,
        storeName: 'Maria Sari-Sari',
        storeSlug: 'maria',
        deliveryFee: 20,
      ),
    );
    await cache.save(session);
    final loaded = await cache.read();
    expect(loaded, isNotNull);
    expect(loaded!.user.email, 'maria@shop.com');
    expect(loaded.user.posRole, 'staff');
    expect(loaded.vendor.storeName, 'Maria Sari-Sari');
    expect(loaded.vendor.deliveryFee, 20.0);
  });
}
