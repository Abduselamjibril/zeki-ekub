import 'instalment.dart';
import 'user.dart';

class EkubMember {
  const EkubMember({
    required this.id,
    required this.ekubId,
    required this.userId,
    required this.claimState,
    this.claimReservationOrder,
    required this.creditStatus,
    this.creditAmount,
    this.creditDisbursedAt,
    this.user,
    this.instalments = const [],
  });

  final int id;
  final int ekubId;
  final int userId;
  final String claimState;
  final int? claimReservationOrder;
  final String creditStatus;
  final String? creditAmount;
  final String? creditDisbursedAt;
  final AppUser? user;
  final List<Instalment> instalments;

  factory EkubMember.fromJson(Map<String, dynamic> json) {
    final rawInst = json['instalments'] as List?;
    return EkubMember(
      id: (json['id'] as num).toInt(),
      ekubId: (json['ekub_id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      claimState: json['claim_state']?.toString() ?? 'NOT_CLAIMED',
      claimReservationOrder: (json['claim_reservation_order'] as num?)?.toInt(),
      creditStatus: json['credit_status']?.toString() ?? 'NONE',
      creditAmount: json['credit_amount']?.toString(),
      creditDisbursedAt: json['credit_disbursed_at']?.toString(),
      user: json['user'] is Map<String, dynamic>
          ? AppUser.fromJson(json['user'] as Map<String, dynamic>)
          : null,
      instalments: rawInst != null
          ? rawInst.map((e) => Instalment.fromJson(e as Map<String, dynamic>)).toList()
          : const [],
    );
  }
}
