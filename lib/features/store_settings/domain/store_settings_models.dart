import '../../../core/utils/json_parsers.dart';

class StoreDetail {
  const StoreDetail({
    required this.id,
    required this.storeName,
    required this.storeSlug,
    required this.storeUrl,
    this.contactPhone = '',
    this.address = '',
    this.isOpen = true,
    this.effectiveIsOpen = true,
    this.statusReason = '',
    this.todayHoursLabel = '',
    this.allowPickup = true,
    this.allowDelivery = false,
    this.deliveryFee = 0,
    this.minDeliveryAmount = 0,
    this.acceptsCash = true,
    this.acceptsOnlinePayment = true,
    this.pointsToWifiRate = 0,
    this.freeWifiMinutesPerOrder = 0,
    this.cashoutAccountName = '',
    this.cashoutGcashNumber = '',
    this.cashoutEmail = '',
  });

  final int id;
  final String storeName;
  final String storeSlug;
  final String storeUrl;
  final String contactPhone;
  final String address;
  final bool isOpen;
  final bool effectiveIsOpen;
  final String statusReason;
  final String todayHoursLabel;
  final bool allowPickup;
  final bool allowDelivery;
  final double deliveryFee;
  final double minDeliveryAmount;
  final bool acceptsCash;
  final bool acceptsOnlinePayment;
  final double pointsToWifiRate;
  final int freeWifiMinutesPerOrder;
  final String cashoutAccountName;
  final String cashoutGcashNumber;
  final String cashoutEmail;

  factory StoreDetail.fromJson(Map<String, dynamic> json) {
    final s = json['store'] is Map
        ? Map<String, dynamic>.from(json['store'] as Map)
        : json;
    final slug = (s['store_slug'] ?? '').toString();
    final url = (json['store_url'] ??
            (slug.isNotEmpty ? 'https://shop.aranestech.com/$slug' : ''))
        .toString();
    return StoreDetail(
      id: parseInt(s['id']),
      storeName: (s['store_name'] ?? 'AranesTech Store').toString(),
      storeSlug: slug,
      storeUrl: url,
      contactPhone: (s['contact_phone'] ?? '').toString(),
      address: (s['address'] ?? '').toString(),
      isOpen: parseBool(s['is_open'], fallback: true),
      effectiveIsOpen: parseBool(s['effective_is_open'], fallback: true),
      statusReason: (s['status_reason'] ?? '').toString(),
      todayHoursLabel: (s['today_hours_label'] ?? '').toString(),
      allowPickup: parseBool(s['allow_pickup'], fallback: true),
      allowDelivery: parseBool(s['allow_delivery']),
      deliveryFee: parseDouble(s['delivery_fee']),
      minDeliveryAmount: parseDouble(s['min_delivery_amount']),
      acceptsCash: parseBool(s['accepts_cash'], fallback: true),
      acceptsOnlinePayment:
          parseBool(s['accepts_online_payment'], fallback: true),
      pointsToWifiRate: parseDouble(s['points_to_wifi_rate']),
      freeWifiMinutesPerOrder: parseInt(s['free_wifi_minutes_per_order']),
      cashoutAccountName: (s['cashout_account_name'] ?? '').toString(),
      cashoutGcashNumber: (s['cashout_gcash_number'] ?? '').toString(),
      cashoutEmail: (s['cashout_email'] ?? '').toString(),
    );
  }
}
