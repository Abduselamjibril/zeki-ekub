import 'ekub_member.dart';

class Ekub {
  const Ekub({
    required this.id,
    required this.collectorId,
    required this.name,
    required this.type,
    required this.baseAmount,
    required this.commissionType,
    required this.commissionValue,
    required this.frequency,
    this.customIntervalDays,
    required this.totalRounds,
    required this.startDate,
    required this.status,
    required this.automaticDrawEnabled,
    this.drawSchedule,
    required this.drawReminderLeadMinutes,
    this.maturityPayoutStatus,
    this.membersCount,
    this.members = const [],
  });

  final int id;
  final int collectorId;
  final String name;
  final String type;
  final String baseAmount;
  final String commissionType;
  final String commissionValue;
  final String frequency;
  final int? customIntervalDays;
  final int totalRounds;
  final String startDate;
  final String status;
  final bool automaticDrawEnabled;
  final Map<String, dynamic>? drawSchedule;
  final int drawReminderLeadMinutes;
  final String? maturityPayoutStatus;
  final int? membersCount;
  final List<EkubMember> members;

  bool get isGroup => type == 'GROUP_ROTATING';
  bool get isIndividual => type == 'INDIVIDUAL_DAILY_CREDIT';

  factory Ekub.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'] as List?;
    return Ekub(
      id: (json['id'] as num).toInt(),
      collectorId: (json['collector_id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      type: json['type']?.toString() ?? 'GROUP_ROTATING',
      baseAmount: json['base_amount']?.toString() ?? '0.00',
      commissionType: json['commission_type']?.toString() ?? 'PERCENTAGE',
      commissionValue: json['commission_value']?.toString() ?? '0.00',
      frequency: json['frequency']?.toString() ?? 'DAILY',
      customIntervalDays: (json['custom_interval_days'] as num?)?.toInt(),
      totalRounds: (json['total_rounds'] as num?)?.toInt() ?? 1,
      startDate: json['start_date']?.toString() ?? '',
      status: json['status']?.toString() ?? 'DRAFT',
      automaticDrawEnabled: json['automatic_draw_enabled'] as bool? ?? false,
      drawSchedule: json['draw_schedule'] is Map<String, dynamic>
          ? json['draw_schedule'] as Map<String, dynamic>
          : null,
      drawReminderLeadMinutes: (json['draw_reminder_lead_minutes'] as num?)?.toInt() ?? 1440,
      maturityPayoutStatus: json['maturity_payout_status']?.toString(),
      membersCount: (json['members_count'] as num?)?.toInt(),
      members: rawMembers != null
          ? rawMembers.map((e) => EkubMember.fromJson(e as Map<String, dynamic>)).toList()
          : const [],
    );
  }
}
