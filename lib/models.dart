class CouponItem {
  final int userCouponId;
  final String status;
  final String statusShow;
  final String code;

  final String titulo;
  final String especialidade;
  final String discountType;
  final String discountValue;
  final String validUntil;

  CouponItem({
    required this.userCouponId,
    required this.status,
    required this.statusShow,
    required this.code,
    required this.titulo,
    required this.especialidade,
    required this.discountType,
    required this.discountValue,
    required this.validUntil,
  });

  factory CouponItem.fromJson(Map<String, dynamic> j) {
    return CouponItem(
      userCouponId: (j['user_coupon_id'] ?? 0) as int,
      status: (j['status'] ?? '') as String,
      statusShow: (j['status_show'] ?? j['status'] ?? '') as String,
      code: (j['code'] ?? '') as String,
      titulo: (j['titulo'] ?? '') as String,
      especialidade: (j['especialidade'] ?? '') as String,
      discountType: (j['discount_type'] ?? '') as String,
      discountValue: (j['discount_value'] ?? '').toString(),
      validUntil: (j['valid_until'] ?? '') as String,
    );
  }

  String get descontoLabel {
    if (discountType == 'PERCENT') return '$discountValue%';
    return 'R\$ $discountValue';
  }
}
