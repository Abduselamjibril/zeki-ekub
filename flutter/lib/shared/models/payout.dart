import 'ekub.dart';
import 'user.dart';

class PayoutEvent {
  const PayoutEvent({
    required this.id,
    required this.eventType,
    this.reasonOrResolution,
    this.correctedPayoutId,
    this.actor,
    this.createdAt,
  });

  final int id;
  final String eventType;
  final String? reasonOrResolution;
  final int? correctedPayoutId;
  final AppUser? actor;
  final String? createdAt;

  factory PayoutEvent.fromJson(Map<String, dynamic> json) {
    return PayoutEvent(
      id: (json['id'] as num).toInt(),
      eventType: json['event_type']?.toString() ?? '',
      reasonOrResolution: json['reason_or_resolution']?.toString(),
      correctedPayoutId: (json['corrected_payout_id'] as num?)?.toInt(),
      actor: json['actor'] is Map<String, dynamic>
          ? AppUser.fromJson(json['actor'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at']?.toString(),
    );
  }
}

class Payout {
  const Payout({
    required this.id,
    required this.ekubId,
    required this.ekubMemberId,
    required this.recipientUserId,
    this.drawId,
    this.creditRequestId,
    required this.payoutType,
    required this.amount,
    required this.paidAt,
    this.paymentMethod,
    this.transactionRef,
    required this.hasSlip,
    required this.status,
    this.ekub,
    this.recipient,
    this.events = const [],
  });

  final int id;
  final int ekubId;
  final int ekubMemberId;
  final int recipientUserId;
  final int? drawId;
  final int? creditRequestId;
  final String payoutType;
  final String amount;
  final String paidAt;
  final String? paymentMethod;
  final String? transactionRef;
  final bool hasSlip;
  final String status;
  final Ekub? ekub;
  final AppUser? recipient;
  final List<PayoutEvent> events;

  bool get hasBeenCorrected => events.any((e) => e.eventType == 'CORRECTED');

  bool get canConfirm =>
      !hasBeenCorrected &&
      (status == 'AWAITING_RECIPIENT_CONFIRMATION' || status == 'RESOLUTION_RECORDED');

  bool get canDispute =>
      !hasBeenCorrected &&
      (status == 'AWAITING_RECIPIENT_CONFIRMATION' || status == 'RESOLUTION_RECORDED');

  factory Payout.fromJson(Map<String, dynamic> json) {
    final rawEvents = json['events'] as List?;
    return Payout(
      id: (json['id'] as num).toInt(),
      ekubId: (json['ekub_id'] as num?)?.toInt() ?? 0,
      ekubMemberId: (json['ekub_member_id'] as num?)?.toInt() ?? 0,
      recipientUserId: (json['recipient_user_id'] as num?)?.toInt() ?? 0,
      drawId: (json['draw_id'] as num?)?.toInt(),
      creditRequestId: (json['credit_request_id'] as num?)?.toInt(),
      payoutType: json['payout_type']?.toString() ?? '',
      amount: json['amount']?.toString() ?? '0.00',
      paidAt: json['paid_at']?.toString() ?? '',
      paymentMethod: json['payment_method']?.toString(),
      transactionRef: json['transaction_ref']?.toString(),
      hasSlip: json['has_slip'] as bool? ?? (json['slip_path'] != null),
      status: json['status']?.toString() ?? '',
      ekub: json['ekub'] is Map<String, dynamic>
          ? Ekub.fromJson(json['ekub'] as Map<String, dynamic>)
          : null,
      recipient: json['recipient'] is Map<String, dynamic>
          ? AppUser.fromJson(json['recipient'] as Map<String, dynamic>)
          : null,
      events: rawEvents != null
          ? rawEvents.map((e) => PayoutEvent.fromJson(e as Map<String, dynamic>)).toList()
          : const [],
    );
  }
}
