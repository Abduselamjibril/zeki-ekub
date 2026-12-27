import 'ekub.dart';
import 'ekub_member.dart';
import 'user.dart';

class ClaimResponse {
  const ClaimResponse({
    required this.id,
    required this.userId,
    required this.response,
    this.comment,
    this.user,
    this.createdAt,
  });

  final int id;
  final int userId;
  final String response;
  final String? comment;
  final AppUser? user;
  final String? createdAt;

  factory ClaimResponse.fromJson(Map<String, dynamic> json) {
    return ClaimResponse(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      response: json['response']?.toString() ?? '',
      comment: json['comment']?.toString(),
      user: json['user'] is Map<String, dynamic>
          ? AppUser.fromJson(json['user'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at']?.toString(),
    );
  }
}

class ClaimRequest {
  const ClaimRequest({
    required this.id,
    required this.ekubId,
    required this.ekubMemberId,
    required this.requestType,
    this.requestedRound,
    this.resolvedRound,
    this.reservationOrder,
    required this.status,
    this.resolutionMethod,
    this.memberNote,
    this.collectorDecisionReason,
    this.decidedAt,
    this.drawId,
    this.createdAt,
    this.ekub,
    this.member,
    this.responses = const [],
  });

  final int id;
  final int ekubId;
  final int ekubMemberId;
  final String requestType;
  final int? requestedRound;
  final int? resolvedRound;
  final int? reservationOrder;
  final String status;
  final String? resolutionMethod;
  final String? memberNote;
  final String? collectorDecisionReason;
  final String? decidedAt;
  final int? drawId;
  final String? createdAt;
  final Ekub? ekub;
  final EkubMember? member;
  final List<ClaimResponse> responses;

  bool get hasDisagreement => responses.any(
        (r) => r.response == 'DISAGREE' || r.response == 'INTERESTED',
      );

  factory ClaimRequest.fromJson(Map<String, dynamic> json) {
    final rawResp = json['responses'] as List?;
    return ClaimRequest(
      id: (json['id'] as num).toInt(),
      ekubId: (json['ekub_id'] as num?)?.toInt() ?? 0,
      ekubMemberId: (json['ekub_member_id'] as num?)?.toInt() ?? 0,
      requestType: json['request_type']?.toString() ?? '',
      requestedRound: (json['requested_round'] as num?)?.toInt(),
      resolvedRound: (json['resolved_round'] as num?)?.toInt(),
      reservationOrder: (json['reservation_order'] as num?)?.toInt(),
      status: json['status']?.toString() ?? '',
      resolutionMethod: json['resolution_method']?.toString(),
      memberNote: json['member_note']?.toString(),
      collectorDecisionReason: json['collector_decision_reason']?.toString(),
      decidedAt: json['decided_at']?.toString(),
      drawId: (json['draw_id'] as num?)?.toInt(),
      createdAt: json['created_at']?.toString(),
      ekub: json['ekub'] is Map<String, dynamic>
          ? Ekub.fromJson(json['ekub'] as Map<String, dynamic>)
          : null,
      member: json['member'] is Map<String, dynamic>
          ? EkubMember.fromJson(json['member'] as Map<String, dynamic>)
          : null,
      responses: rawResp != null
          ? rawResp.map((e) => ClaimResponse.fromJson(e as Map<String, dynamic>)).toList()
          : const [],
    );
  }
}
