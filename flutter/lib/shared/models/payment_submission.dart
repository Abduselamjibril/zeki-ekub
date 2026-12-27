import 'instalment.dart';
import 'user.dart';

class PaymentSubmission {
  const PaymentSubmission({
    required this.id,
    required this.instalmentId,
    required this.userId,
    required this.submittedAmount,
    required this.paymentMethod,
    this.transactionRef,
    required this.hasReceipt,
    required this.status,
    this.rejectionReason,
    this.verifiedAt,
    this.createdAt,
    this.user,
    this.instalment,
  });

  final int id;
  final int instalmentId;
  final int userId;
  final String submittedAmount;
  final String paymentMethod;
  final String? transactionRef;
  final bool hasReceipt;
  final String status;
  final String? rejectionReason;
  final String? verifiedAt;
  final String? createdAt;
  final AppUser? user;
  final Instalment? instalment;

  factory PaymentSubmission.fromJson(Map<String, dynamic> json) {
    return PaymentSubmission(
      id: (json['id'] as num).toInt(),
      instalmentId: (json['instalment_id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      submittedAmount: json['submitted_amount']?.toString() ?? '0.00',
      paymentMethod: json['payment_method']?.toString() ?? '',
      transactionRef: json['transaction_ref']?.toString(),
      hasReceipt: json['has_receipt'] as bool? ?? (json['receipt_image_path'] != null),
      status: json['status']?.toString() ?? 'PENDING',
      rejectionReason: json['rejection_reason']?.toString(),
      verifiedAt: json['verified_at']?.toString(),
      createdAt: json['created_at']?.toString(),
      user: json['user'] is Map<String, dynamic>
          ? AppUser.fromJson(json['user'] as Map<String, dynamic>)
          : null,
      instalment: json['instalment'] is Map<String, dynamic>
          ? Instalment.fromJson(json['instalment'] as Map<String, dynamic>)
          : null,
    );
  }
}
