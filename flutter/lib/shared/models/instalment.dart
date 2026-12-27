import 'ekub.dart';
import 'user.dart';

class Instalment {
  const Instalment({
    required this.id,
    required this.ekubId,
    required this.ekubMemberId,
    required this.userId,
    required this.roundNumber,
    required this.dueDate,
    required this.baseAmount,
    required this.commissionAmount,
    required this.totalAmount,
    required this.status,
    this.paidAt,
    this.ekub,
    this.user,
  });

  final int id;
  final int ekubId;
  final int ekubMemberId;
  final int userId;
  final int roundNumber;
  final String dueDate;
  final String baseAmount;
  final String commissionAmount;
  final String totalAmount;
  final String status;
  final String? paidAt;
  final Ekub? ekub;
  final AppUser? user;

  bool get canSubmit => status == 'UNPAID' || status == 'OVERDUE' || status == 'REJECTED';

  factory Instalment.fromJson(Map<String, dynamic> json) {
    return Instalment(
      id: (json['id'] as num).toInt(),
      ekubId: (json['ekub_id'] as num?)?.toInt() ?? 0,
      ekubMemberId: (json['ekub_member_id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      roundNumber: (json['round_number'] as num?)?.toInt() ?? 0,
      dueDate: json['due_date']?.toString() ?? '',
      baseAmount: json['base_amount']?.toString() ?? '0.00',
      commissionAmount: json['commission_amount']?.toString() ?? '0.00',
      totalAmount: json['total_amount']?.toString() ?? '0.00',
      status: json['status']?.toString() ?? 'UNPAID',
      paidAt: json['paid_at']?.toString(),
      ekub: json['ekub'] is Map<String, dynamic>
          ? Ekub.fromJson(json['ekub'] as Map<String, dynamic>)
          : null,
      user: json['user'] is Map<String, dynamic>
          ? AppUser.fromJson(json['user'] as Map<String, dynamic>)
          : null,
    );
  }
}
