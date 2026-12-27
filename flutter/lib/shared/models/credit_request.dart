import 'ekub.dart';
import 'ekub_member.dart';

class CreditRequest {
  const CreditRequest({
    required this.id,
    required this.ekubId,
    required this.ekubMemberId,
    required this.origin,
    required this.memberApprovalStatus,
    this.memberApprovedAt,
    required this.status,
    this.memberNote,
    this.decisionReason,
    this.decidedAt,
    this.createdAt,
    this.ekub,
    this.member,
  });

  final int id;
  final int ekubId;
  final int ekubMemberId;
  final String origin;
  final String memberApprovalStatus;
  final String? memberApprovedAt;
  final String status;
  final String? memberNote;
  final String? decisionReason;
  final String? decidedAt;
  final String? createdAt;
  final Ekub? ekub;
  final EkubMember? member;

  factory CreditRequest.fromJson(Map<String, dynamic> json) {
    return CreditRequest(
      id: (json['id'] as num).toInt(),
      ekubId: (json['ekub_id'] as num?)?.toInt() ?? 0,
      ekubMemberId: (json['ekub_member_id'] as num?)?.toInt() ?? 0,
      origin: json['origin']?.toString() ?? '',
      memberApprovalStatus: json['member_approval_status']?.toString() ?? '',
      memberApprovedAt: json['member_approved_at']?.toString(),
      status: json['status']?.toString() ?? '',
      memberNote: json['member_note']?.toString(),
      decisionReason: json['decision_reason']?.toString(),
      decidedAt: json['decided_at']?.toString(),
      createdAt: json['created_at']?.toString(),
      ekub: json['ekub'] is Map<String, dynamic>
          ? Ekub.fromJson(json['ekub'] as Map<String, dynamic>)
          : null,
      member: json['member'] is Map<String, dynamic>
          ? EkubMember.fromJson(json['member'] as Map<String, dynamic>)
          : null,
    );
  }
}
