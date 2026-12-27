import 'user.dart';

class Draw {
  const Draw({
    required this.id,
    required this.ekubId,
    required this.roundNumber,
    required this.winnerUserId,
    required this.drawMethod,
    this.eligiblePoolSnapshot = const [],
    required this.collectorOverride,
    this.notes,
    this.drawnAt,
    this.payoutStatus,
    this.winner,
  });

  final int id;
  final int ekubId;
  final int roundNumber;
  final int winnerUserId;
  final String drawMethod;
  final List<int> eligiblePoolSnapshot;
  final bool collectorOverride;
  final String? notes;
  final String? drawnAt;
  final String? payoutStatus;
  final AppUser? winner;

  factory Draw.fromJson(Map<String, dynamic> json) {
    final pool = json['eligible_pool_snapshot'] as List?;
    return Draw(
      id: (json['id'] as num).toInt(),
      ekubId: (json['ekub_id'] as num?)?.toInt() ?? 0,
      roundNumber: (json['round_number'] as num?)?.toInt() ?? 0,
      winnerUserId: (json['winner_user_id'] as num?)?.toInt() ?? 0,
      drawMethod: json['draw_method']?.toString() ?? '',
      eligiblePoolSnapshot: pool != null ? pool.map((e) => (e as num).toInt()).toList() : const [],
      collectorOverride: json['collector_override'] as bool? ?? false,
      notes: json['notes']?.toString(),
      drawnAt: json['drawn_at']?.toString(),
      payoutStatus: json['payout_status']?.toString(),
      winner: json['winner'] is Map<String, dynamic>
          ? AppUser.fromJson(json['winner'] as Map<String, dynamic>)
          : null,
    );
  }
}
