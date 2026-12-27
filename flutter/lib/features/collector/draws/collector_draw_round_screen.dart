import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../dashboard/collector_dashboard_screen.dart';
import '../ekubs/collector_ekub_detail_screen.dart';
import '../ekubs/collector_ekubs_screen.dart';

final drawRoundStatusProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, ({int ekubId, int round})>((ref, args) {
  return ref.watch(ekubRepositoryProvider).fetchDrawRoundStatus(args.ekubId, args.round);
});

class CollectorDrawRoundScreen extends ConsumerStatefulWidget {
  const CollectorDrawRoundScreen({super.key, required this.ekubId, required this.round});

  final int ekubId;
  final int round;

  @override
  ConsumerState<CollectorDrawRoundScreen> createState() => _CollectorDrawRoundScreenState();
}

class _CollectorDrawRoundScreenState extends ConsumerState<CollectorDrawRoundScreen> {
  bool _overrideUnpaid = false;
  int? _selectedWinnerId;
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final args = (ekubId: widget.ekubId, round: widget.round);
    final roundAsync = ref.watch(drawRoundStatusProvider(args));
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('${s.tr('Round', 'ዙር')} ${widget.round} ${s.drawReadinessTitle}'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(drawRoundStatusProvider(args)),
        child: AsyncValueWidget<Map<String, dynamic>>(
          value: roundAsync,
          onRetry: () => ref.invalidate(drawRoundStatusProvider(args)),
          data: (d) {
            final drawRound = d['draw_round'] as Map<String, dynamic>? ?? {};
            final autoEnabled = d['automatic_draw_enabled'] as bool? ?? false;
            final allPaid = d['all_members_paid'] as bool? ?? false;
            final paidMembers = (d['paid_members'] as List? ?? []).cast<Map<String, dynamic>>();
            final unpaidMembers = (d['unpaid_members'] as List? ?? []).cast<Map<String, dynamic>>();
            final eligiblePaid = (d['eligible_paid_members'] as List? ?? []).cast<Map<String, dynamic>>();
            final status = drawRound['status']?.toString() ?? 'WAITING_FOR_PAYMENTS';

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(s.tr('Status', 'ሁኔታ'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                            ),
                            StatusBadge(status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('${s.tr('Scheduled', 'የተያዘለት ጊዜ')}: ${Formatters.dateTime(drawRound['scheduled_at']?.toString())}'),
                        Text('${s.tr('Automatic Mode', 'ራስ-ሰር ሁነታ')}: ${autoEnabled ? s.tr('Enabled (requires your approval)', 'ነቅቷል (የእርስዎን ፈቃድ ይጠይቃል)') : s.tr('Off (manual draw)', 'ጠፍቷል (በእጅ እጣ)')}'),
                        Text('${s.tr('All Members Paid', 'ሁሉም አባላት ከፍለዋል')}: ${allPaid ? s.tr('Yes', 'አዎ') : '${s.tr('No', 'አይ')} (${unpaidMembers.length} ${s.tr('unpaid', 'ያልከፈሉ')})'}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('${s.tr('Eligible Paid Pool', 'ብቁ የከፈሉ አባላት')} (${eligiblePaid.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                ...eligiblePaid.map((u) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.check_circle, color: Colors.green),
                      title: Text(u['full_name']?.toString() ?? ''),
                      subtitle: Text(u['phone_number']?.toString() ?? ''),
                    )),
                if (unpaidMembers.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('${s.tr('Unpaid & Excluded', 'ያልከፈሉና የተገለሉ')} (${unpaidMembers.length})', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                  ...unpaidMembers.map((u) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.warning_amber, color: Colors.red),
                        title: Text(u['full_name']?.toString() ?? ''),
                        subtitle: Text(s.tr('Still owes this instalment; excluded from draw', 'የዚህን ዙር ክፍያ አልከፈሉም፤ ከእጣው ተገለዋል')),
                      )),
                ],
                if (status != 'COMPLETED') ...[
                  const Divider(height: 28),
                  if (!allPaid)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.tr('Override unpaid members', 'ያልከፈሉ አባላትን እለፍ')),
                      subtitle: Text(s.tr('Run draw using eligible paid members only; unpaid members remain liable.', 'የከፈሉትን ብቻ በማሳተፍ እጣ አውጣ፤ ያልከፈሉት እዳቸውን ይከፍላሉ።')),
                      value: _overrideUnpaid,
                      onChanged: (v) async {
                        if (v) {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(s.tr('Confirm Unpaid Override', 'ያልከፈሉትን ማለፍ አረጋግጥ')),
                              content: Text(
                                s.tr(
                                  'Unpaid members will be excluded from this draw and will still owe their instalments. Proceed?',
                                  'ያልከፈሉ አባላት ከዚህ እጣ ይገለላሉ፤ ክፍያቸውን ግን ይከፍላሉ። ይቀጥሉ?',
                                ),
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.tr('Cancel', 'ይቅር'))),
                                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.tr('Confirm Override', 'ማለፍን አረጋግጥ'))),
                              ],
                            ),
                          );
                          if (ok != true) return;
                        }
                        setState(() => _overrideUnpaid = v);
                      },
                    ),
                  if (autoEnabled) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () async {
                        try {
                          await ref.read(ekubRepositoryProvider).approveAutomaticDraw(
                                widget.ekubId,
                                widget.round,
                                overrideUnpaid: _overrideUnpaid,
                              );
                          ref.invalidate(drawRoundStatusProvider(args));
                          ref.invalidate(collectorDrawHistoryProvider(widget.ekubId));
                          ref.invalidate(collectorEkubDetailProvider(widget.ekubId));
                          ref.invalidate(collectorEkubsProvider);
                          ref.invalidate(collectorDashboardProvider);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        }
                      },
                      icon: const Icon(Icons.verified_outlined),
                      label: Text(s.tr('Approve Automatic Draw', 'ራስ-ሰር እጣን አጽድቅ')),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(s.tr('Record Manual Draw', 'በእጅ የወጣ እጣ መዝግብ'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  AppDropdownField<int>(
                    label: s.tr('Select Eligible Paid Winner', 'ብቁ የከፈለ አሸናፊ ይምረጡ'),
                    value: _selectedWinnerId,
                    options: eligiblePaid
                        .map((u) => AppDropdownOption<int>(
                              value: (u['id'] as num).toInt(),
                              label: '${u['full_name']} (${u['phone_number']})',
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedWinnerId = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesCtrl,
                    decoration: InputDecoration(labelText: s.tr('Notes (optional)', 'ማስታወሻ (አማራጭ)')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _selectedWinnerId == null
                        ? null
                        : () async {
                            try {
                              await ref.read(ekubRepositoryProvider).runManualDraw(
                                    widget.ekubId,
                                    widget.round,
                                    winnerUserId: _selectedWinnerId!,
                                    overrideUnpaid: _overrideUnpaid,
                                    notes: _notesCtrl.text.trim(),
                                  );
                              ref.invalidate(drawRoundStatusProvider(args));
                              ref.invalidate(collectorDrawHistoryProvider(widget.ekubId));
                              ref.invalidate(collectorEkubDetailProvider(widget.ekubId));
                              ref.invalidate(collectorEkubsProvider);
                              ref.invalidate(collectorDashboardProvider);
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                              }
                            }
                          },
                    icon: const Icon(Icons.edit_note),
                    label: Text('${s.tr('Record Manual Draw', 'በእጅ እጣ መዝግብ')} (${paidMembers.length} ${s.tr('paid', 'የከፈሉ')})'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
