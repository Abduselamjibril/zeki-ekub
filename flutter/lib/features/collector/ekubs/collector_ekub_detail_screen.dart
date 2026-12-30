import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/image_helper.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/zoomable_image_dialog.dart';
import '../../../shared/models/claim_request.dart';
import '../../../shared/models/draw.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/models/ekub_member.dart';
import '../../../shared/models/instalment.dart';
import '../../../shared/models/payment_submission.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../dashboard/collector_dashboard_screen.dart';
import 'collector_ekubs_screen.dart';

final collectorEkubDetailProvider = FutureProvider.autoDispose.family<Ekub, int>((ref, id) {
  return ref.watch(ekubRepositoryProvider).fetchCollectorEkubDetail(id);
});

final collectorPaymentQueueProvider = FutureProvider.autoDispose.family<List<PaymentSubmission>, int>((ref, id) {
  return ref.watch(ekubRepositoryProvider).fetchPaymentQueue(id);
});

final collectorDrawHistoryProvider = FutureProvider.autoDispose.family<List<Draw>, int>((ref, id) {
  return ref.watch(ekubRepositoryProvider).fetchDrawHistory(id);
});

final collectorReservedProvider = FutureProvider.autoDispose.family<List<ClaimRequest>, int>((ref, id) {
  return ref.watch(ekubRepositoryProvider).fetchReservedPositions(id);
});

final collectorExceptionDecisionsProvider = FutureProvider.autoDispose.family<List<ClaimRequest>, int>((ref, id) {
  return ref.watch(ekubRepositoryProvider).fetchExceptionDecisions(id);
});

final collectorPaymentMatrixProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, ({int ekubId, int round})>((ref, args) {
  return ref.watch(ekubRepositoryProvider).fetchPaymentMatrix(args.ekubId, args.round);
});

class CollectorEkubDetailScreen extends ConsumerStatefulWidget {
  const CollectorEkubDetailScreen({super.key, required this.ekubId});

  final int ekubId;

  @override
  ConsumerState<CollectorEkubDetailScreen> createState() => _CollectorEkubDetailScreenState();
}

class _CollectorEkubDetailScreenState extends ConsumerState<CollectorEkubDetailScreen> {
  int _selectedRound = 1;

  @override
  Widget build(BuildContext context) {
    final ekubAsync = ref.watch(collectorEkubDetailProvider(widget.ekubId));
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.ekubManagement),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: AsyncValueWidget<Ekub>(
        value: ekubAsync,
        onRetry: () => ref.invalidate(collectorEkubDetailProvider(widget.ekubId)),
        data: (ekub) {
          return DefaultTabController(
            length: ekub.isIndividual ? 3 : 4,
            child: Column(
              children: [
                _HeaderCard(ekub: ekub, onRefresh: () => ref.invalidate(collectorEkubDetailProvider(widget.ekubId))),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: s.membersAndSetup),
                    Tab(text: s.proofQueue),
                    Tab(text: ekub.isIndividual ? s.instalmentsTab : s.roundMatrix),
                    if (!ekub.isIndividual) Tab(text: s.drawsAndHistory),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _MembersTab(ekub: ekub, onChanged: () => ref.invalidate(collectorEkubDetailProvider(widget.ekubId))),
                      _ProofQueueTab(ekubId: ekub.id),
                      _MatrixTab(
                        ekub: ekub,
                        selectedRound: _selectedRound,
                        onRoundChanged: (r) => setState(() => _selectedRound = r),
                      ),
                      if (!ekub.isIndividual) _DrawsTab(ekub: ekub, selectedRound: _selectedRound),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeaderCard extends ConsumerWidget {
  const _HeaderCard({required this.ekub, required this.onRefresh});

  final Ekub ekub;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(ekub.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ),
                StatusBadge(ekub.maturityPayoutStatus == 'NOT_PAID' ? 'COMPLETED — PAYOUT UNPAID' : ekub.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${Formatters.money(ekub.baseAmount)} • ${ekub.frequency} • ${ekub.totalRounds} ${s.rounds} • ${s.tr('Auto-draw', 'አውቶ እጣ')}: ${ekub.automaticDrawEnabled ? s.tr('ON', 'በርቷል') : s.tr('OFF', 'ጠፍቷል')}',
            ),
            if (ekub.isIndividual && ekub.maturityPayoutStatus != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Text('${s.tr('Payout Status', 'የክፍያ ሁኔታ')}: ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  StatusBadge(ekub.maturityPayoutStatus!),
                ],
              ),
            ],
            if (ekub.status == 'DRAFT') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await ref.read(ekubRepositoryProvider).activateEkub(ekub.id);
                        onRefresh();
                        ref.invalidate(collectorEkubsProvider);
                        ref.invalidate(collectorDrawHistoryProvider(ekub.id));
                        ref.invalidate(collectorDashboardProvider);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      }
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: Text(s.tr('Activate Ekub', 'እቁብ አስጀምር')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showEditDialog(context, ref),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(s.tr('Edit', 'አርትዕ')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await ref.read(ekubRepositoryProvider).deleteDraftEkub(ekub.id);
                        ref.invalidate(collectorEkubsProvider);
                        ref.invalidate(collectorDashboardProvider);
                        if (context.mounted) context.pop();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: Text(s.tr('Delete Draft', 'ረቂቅ ሰርዝ')),
                  ),
                ],
              ),
            ],
            if (ekub.status == 'ACTIVE' || ekub.status == 'COMPLETED') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (ekub.status == 'ACTIVE')
                    OutlinedButton.icon(
                      onPressed: () => _showEditDialog(context, ref),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(s.tr('Edit Settings', 'ቅንብር አርትዕ')),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _confirmDeactivate(context, ref),
                    icon: const Icon(Icons.pause_circle_outline),
                    label: Text(s.tr('Deactivate', 'አግድ')),
                  ),
                ],
              ),
            ],
            if (ekub.status == 'INACTIVE') ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () async {
                  try {
                    await ref.read(ekubRepositoryProvider).reactivateEkub(ekub.id);
                    onRefresh();
                    ref.invalidate(collectorEkubsProvider);
                    ref.invalidate(collectorDashboardProvider);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  }
                },
                icon: const Icon(Icons.play_circle_outline),
                label: Text(s.tr('Reactivate Ekub', 'እንደገና አንቃ')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeactivate(BuildContext context, WidgetRef ref) async {
    final s = ref.read(stringsProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.tr('Deactivate Ekub?', 'እቁቡ ይታገድ?')),
        content: Text(s.tr(
          'This pauses draws and marks the Ekub inactive. You can reactivate it anytime.',
          'ይህ ዕጣዎችን ያቆማል እና እቁቡን ቦዘኔ ያደርገዋል። በማንኛውም ጊዜ እንደገና ማንቃት ይችላሉ።',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.tr('Cancel', 'ይቅር'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.tr('Deactivate', 'አግድ'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(ekubRepositoryProvider).deactivateEkub(ekub.id);
      onRefresh();
      ref.invalidate(collectorEkubsProvider);
      ref.invalidate(collectorDashboardProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _showEditDialog(BuildContext context, WidgetRef ref) async {
    final isDraft = ekub.status == 'DRAFT';
    final nameCtrl = TextEditingController(text: ekub.name);
    final amountCtrl = TextEditingController(text: ekub.baseAmount);
    final commValCtrl = TextEditingController(text: ekub.commissionValue);
    final roundsCtrl = TextEditingController(text: ekub.totalRounds.toString());
    final customDaysCtrl = TextEditingController(text: ekub.customIntervalDays?.toString() ?? '');
    final leadMinCtrl = TextEditingController(text: ekub.drawReminderLeadMinutes.toString());
    final startCtrl = TextEditingController(text: ekub.startDate);

    String commType = ekub.commissionType;
    String frequency = ekub.frequency;
    bool autoDraw = ekub.automaticDrawEnabled;
    String? dialogError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isDraft ? 'Edit Draft Ekub' : 'Edit Ekub Settings',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                DialogErrorBanner(dialogError),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Ekub Name')),
                if (isDraft) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Base Contribution Amount (ETB)'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: AppDropdownField<String>(
                          label: 'Commission Type',
                          value: commType,
                          options: const [
                            AppDropdownOption(value: 'PERCENTAGE', label: 'Percentage (%)'),
                            AppDropdownOption(value: 'FIXED', label: 'Fixed (ETB)'),
                          ],
                          onChanged: (v) => setState(() => commType = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: commValCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Commission Value'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AppDropdownField<String>(
                    label: 'Frequency',
                    value: frequency,
                    options: const [
                      AppDropdownOption(value: 'DAILY', label: 'Daily'),
                      AppDropdownOption(value: 'EVERY_3_DAYS', label: 'Every 3 Days'),
                      AppDropdownOption(value: 'WEEKLY', label: 'Weekly'),
                      AppDropdownOption(value: 'MONTHLY', label: 'Monthly'),
                      AppDropdownOption(value: 'CUSTOM', label: 'Custom Days'),
                    ],
                    onChanged: (v) => setState(() => frequency = v),
                  ),
                  if (frequency == 'CUSTOM') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customDaysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Custom Interval (days)'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: roundsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Total Rounds'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: startCtrl,
                          decoration: const InputDecoration(labelText: 'Start Date (YYYY-MM-DD)'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Amount, commission, frequency, and rounds are locked after activation.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: leadMinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Draw Reminder Lead (minutes)'),
                ),
                if (ekub.isGroup)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable automatic draw (requires per-round approval)'),
                    value: autoDraw,
                    onChanged: (v) => setState(() => autoDraw = v),
                  ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    setState(() => dialogError = null);
                    try {
                      final payload = <String, dynamic>{
                        'name': nameCtrl.text.trim(),
                        'draw_reminder_lead_minutes': int.tryParse(leadMinCtrl.text.trim()) ?? ekub.drawReminderLeadMinutes,
                        if (ekub.isGroup) 'automatic_draw_enabled': autoDraw,
                        if (isDraft) ...{
                          'base_amount': double.tryParse(amountCtrl.text.trim()) ?? 0,
                          'commission_type': commType,
                          'commission_value': double.tryParse(commValCtrl.text.trim()) ?? 0,
                          'frequency': frequency,
                          if (frequency == 'CUSTOM') 'custom_interval_days': int.tryParse(customDaysCtrl.text.trim()),
                          'total_rounds': int.tryParse(roundsCtrl.text.trim()) ?? 1,
                          'start_date': startCtrl.text.trim(),
                        },
                      };
                      await ref.read(ekubRepositoryProvider).updateEkub(ekub.id, payload);
                      onRefresh();
                      ref.invalidate(collectorEkubsProvider);
                      ref.invalidate(collectorDashboardProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      if (ctx.mounted) setState(() => dialogError = e.toString());
                    }
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MembersTab extends ConsumerWidget {
  const _MembersTab({required this.ekub, required this.onChanged});

  final Ekub ekub;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (ekub.status == 'DRAFT')
          FilledButton.tonalIcon(
            onPressed: () => _showAssignDialog(context, ref),
            icon: const Icon(Icons.group_add),
            label: Text(s.tr('Assign Existing Members', 'አባላትን መድብ')),
          ),
        const SizedBox(height: 8),
        if (ekub.members.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(s.tr('No members assigned yet.', 'እስካሁን አባላት አልተመደቡም።'))),
          ),
        ...ekub.members.map((m) => Card(
              child: ListTile(
                title: Text(m.user?.fullName ?? 'Member #${m.userId}', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${m.user?.phoneNumber ?? ''} • ${s.tr('Claim', 'እጣ')}: ${m.claimState} • ${s.tr('Credit', 'ብድር')}: ${m.creditStatus}'),
                trailing: ekub.isIndividual && ekub.status == 'COMPLETED'
                    ? (ekub.maturityPayoutStatus == 'NOT_PAID'
                        ? FilledButton(
                            onPressed: () => _showRecordPayoutDialog(context, ref, m, 'MATURITY'),
                            child: Text(s.tr('Record Maturity', 'የማብቂያ ክፍያ መዝግብ')),
                          )
                        : (ekub.maturityPayoutStatus != null
                            ? StatusBadge(ekub.maturityPayoutStatus!)
                            : null))
                    : null,
              ),
            )),
      ],
    );
  }

  Future<void> _showAssignDialog(BuildContext context, WidgetRef ref) async {
    final allMembers = await ref.read(ekubRepositoryProvider).searchMembers();
    final existingIds = ekub.members.map((e) => e.userId).toSet();
    final selected = <int>{...existingIds};
    String query = '';
    String? dialogError;

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? allMembers
              : allMembers.where((u) =>
                  u.fullName.toLowerCase().contains(q) ||
                  u.phoneNumber.toLowerCase().contains(q)).toList();
          return AlertDialog(
            title: const Text('Assign Members'),
            content: SizedBox(
              width: 360,
              height: 400,
              child: Column(
                children: [
                  DialogErrorBanner(dialogError),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search by name or phone...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No matching members.'))
                        : ListView(
                            children: filtered.map((u) {
                              return CheckboxListTile(
                                value: selected.contains(u.id),
                                title: Text(u.fullName),
                                subtitle: Text(u.phoneNumber),
                                onChanged: (checked) {
                                  setState(() {
                                    if (ekub.isIndividual) {
                                      selected.clear();
                                      if (checked == true) selected.add(u.id);
                                    } else {
                                      if (checked == true) {
                                        selected.add(u.id);
                                      } else {
                                        selected.remove(u.id);
                                      }
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  final toAssign = selected.difference(existingIds).toList();
                  if (toAssign.isEmpty) {
                    Navigator.pop(ctx);
                    return;
                  }
                  try {
                    await ref.read(ekubRepositoryProvider).assignMembers(ekub.id, toAssign);
                    onChanged();
                    ref.invalidate(collectorEkubsProvider);
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (e) {
                    if (ctx.mounted) setState(() => dialogError = e.toString());
                  }
                },
                child: const Text('Assign'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRecordPayoutDialog(BuildContext context, WidgetRef ref, EkubMember member, String type) async {
    final amountCtrl = TextEditingController();
    final methodCtrl = TextEditingController(text: 'CBE');
    final refCtrl = TextEditingController();
    File? slip;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Record $type Payout'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogErrorBanner(dialogError),
                TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount Paid (ETB)')),
                const SizedBox(height: 10),
                TextField(controller: methodCtrl, decoration: const InputDecoration(labelText: 'Payment Method')),
                const SizedBox(height: 10),
                TextField(controller: refCtrl, decoration: const InputDecoration(labelText: 'Transaction Ref (optional)')),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await ImageHelper.pickAndCompress();
                    if (f != null) setState(() => slip = f);
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(slip == null ? 'Attach Payment Slip' : 'Slip Selected'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (slip == null) {
                  setState(() => dialogError = 'Please attach a payment slip.');
                  return;
                }
                setState(() => dialogError = null);
                try {
                  await ref.read(ekubRepositoryProvider).recordPayout(
                        membershipId: member.id,
                        payoutType: type,
                        amount: amountCtrl.text.trim(),
                        paidAt: DateTime.now().toIso8601String(),
                        paymentMethod: methodCtrl.text.trim(),
                        transactionRef: refCtrl.text.trim(),
                        slipFile: slip!,
                      );
                  onChanged();
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) setState(() => dialogError = e.toString());
                }
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProofQueueTab extends ConsumerWidget {
  const _ProofQueueTab({required this.ekubId});

  final int ekubId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(collectorPaymentQueueProvider(ekubId));
    final s = ref.watch(stringsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(collectorPaymentQueueProvider(ekubId)),
      child: AsyncValueWidget<List<PaymentSubmission>>(
        value: queue,
        onRetry: () => ref.invalidate(collectorPaymentQueueProvider(ekubId)),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(s.tr('No pending payment proofs.', 'ማረጋገጫ የሚጠብቁ ክፍያዎች የሉም።')));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final s = list[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s.user?.fullName ?? ref.read(stringsProvider).tr('Member', 'አባል')} • ${ref.read(stringsProvider).tr('Round', 'ዙር')} ${s.instalment?.roundNumber ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          StatusBadge(s.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${ref.read(stringsProvider).tr('Submitted', 'የቀረበ')}: ${Formatters.money(s.submittedAmount)} • ${s.paymentMethod}'),
                      if (s.transactionRef != null) Text('${ref.read(stringsProvider).tr('Ref', 'መለያ')}: ${s.transactionRef}'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (s.hasReceipt)
                            OutlinedButton.icon(
                              onPressed: () => ZoomableImageDialog.show(
                                context,
                                title: ref.read(stringsProvider).tr('Payment Receipt', 'የክፍያ ደረሰኝ'),
                                apiPath: '/collector/payments/${s.id}/receipt',
                              ),
                              icon: const Icon(Icons.zoom_in),
                              label: Text(ref.read(stringsProvider).tr('View Receipt', 'ደረሰኝ እይ')),
                            ),
                          FilledButton(
                            onPressed: () async {
                              try {
                                await ref.read(ekubRepositoryProvider).approvePayment(s.id);
                                ref.invalidate(collectorPaymentQueueProvider(ekubId));
                                ref.invalidate(collectorEkubDetailProvider(ekubId));
                                ref.invalidate(collectorDashboardProvider);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                }
                              }
                            },
                            child: Text(ref.read(stringsProvider).tr('Approve', 'አጽድቅ')),
                          ),
                          OutlinedButton(
                            onPressed: () => _rejectDialog(context, ref, s.id),
                            child: Text(ref.read(stringsProvider).tr('Reject', 'ውድቅ አድርግ')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _rejectDialog(BuildContext context, WidgetRef ref, int submissionId) async {
    final reasonCtrl = TextEditingController();
    String? dialogError;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Reject Payment Proof'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Rejection Reason (required)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (reasonCtrl.text.trim().length < 3) {
                  setState(() => dialogError = 'Enter at least 3 characters for the rejection reason.');
                  return;
                }
                setState(() => dialogError = null);
                try {
                  await ref.read(ekubRepositoryProvider).rejectPayment(submissionId, reasonCtrl.text.trim());
                  ref.invalidate(collectorPaymentQueueProvider(ekubId));
                  ref.invalidate(collectorEkubDetailProvider(ekubId));
                  ref.invalidate(collectorDashboardProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) setState(() => dialogError = e.toString());
                }
              },
              child: const Text('Reject'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatrixTab extends ConsumerWidget {
  const _MatrixTab({
    required this.ekub,
    required this.selectedRound,
    required this.onRoundChanged,
  });

  final Ekub ekub;
  final int selectedRound;
  final ValueChanged<int> onRoundChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(stringsProvider);

    if (ekub.isIndividual) {
      final instalments = ekub.members.firstOrNull?.instalments ?? const [];
      if (instalments.isEmpty) {
        return Center(child: Text(tr.tr('No instalments generated yet. Activate the Ekub first.', 'ክፍያዎች ገና አልተፈጠሩም። መጀመሪያ እቁቡን ያስጀምሩ።')));
      }
      return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: instalments.length,
        itemBuilder: (_, i) {
          final inst = instalments[i];
          return Card(
            child: ListTile(
              title: Text('${tr.tr('Round', 'ዙር')} ${inst.roundNumber} • ${Formatters.money(inst.totalAmount)}'),
              subtitle: Text('${tr.tr('Due', 'የሚከፈልበት')} ${inst.dueDate}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusBadge(inst.status),
                  if (inst.canSubmit) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        try {
                          await ref.read(ekubRepositoryProvider).recordCashPayment(inst.id);
                          ref.invalidate(collectorEkubDetailProvider(ekub.id));
                          ref.invalidate(collectorEkubsProvider);
                          ref.invalidate(collectorDashboardProvider);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        }
                      },
                      child: Text(tr.tr('Cash', 'በጥሬ ገንዘብ')),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    }

    final matrixArgs = (ekubId: ekub.id, round: selectedRound);
    final matrixAsync = ref.watch(collectorPaymentMatrixProvider(matrixArgs));

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(collectorPaymentMatrixProvider(matrixArgs)),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          AppDropdownField<int>(
            label: tr.tr('Round', 'ዙር'),
            value: selectedRound,
            options: List.generate(ekub.totalRounds, (i) => i + 1)
                .map((r) => AppDropdownOption<int>(value: r, label: '${tr.tr('Round', 'ዙር')} $r'))
                .toList(),
            onChanged: onRoundChanged,
          ),
          const SizedBox(height: 8),
          AsyncValueWidget<List<Map<String, dynamic>>>(
            value: matrixAsync,
            onRetry: () => ref.invalidate(collectorPaymentMatrixProvider(matrixArgs)),
            data: (rows) => Column(
              children: rows.map((row) {
                final member = row['member'] as Map<String, dynamic>?;
                final instJson = row['instalment'] as Map<String, dynamic>?;
                final inst = instJson != null ? Instalment.fromJson(instJson) : null;
                final status = row['status']?.toString() ?? 'NOT_GENERATED';
                return Card(
                  child: ListTile(
                    title: Text(member?['full_name']?.toString() ?? tr.tr('Member', 'አባል')),
                    subtitle: Text(inst != null ? '${tr.tr('Due', 'የመክፈያ ቀን')} ${inst.dueDate} • ${Formatters.money(inst.totalAmount)}' : status),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(status),
                        if (inst != null && inst.canSubmit) ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () async {
                              try {
                                await ref.read(ekubRepositoryProvider).recordCashPayment(inst.id);
                                ref.invalidate(collectorPaymentMatrixProvider(matrixArgs));
                                ref.invalidate(collectorEkubDetailProvider(ekub.id));
                                ref.invalidate(collectorDashboardProvider);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                }
                              }
                            },
                            child: Text(tr.tr('Cash', 'በጥሬ ገንዘብ')),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawsTab extends ConsumerWidget {
  const _DrawsTab({required this.ekub, required this.selectedRound});

  final Ekub ekub;
  final int selectedRound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(collectorDrawHistoryProvider(ekub.id));
    final reserved = ref.watch(collectorReservedProvider(ekub.id));
    final exceptions = ref.watch(collectorExceptionDecisionsProvider(ekub.id));
    final tr = ref.watch(stringsProvider);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (ekub.isGroup && ekub.status == 'ACTIVE')
          FilledButton.icon(
            onPressed: () => context.push('/ekubs/${ekub.id}/draws/$selectedRound'),
            icon: const Icon(Icons.casino_outlined),
            label: Text('${tr.tr('Manage Draw for Round', 'የእጣ አስተዳደር ለዙር')} $selectedRound'),
          ),
        const SizedBox(height: 16),
        Text(
          tr.tr('Reserved Positions (Defer-Last)', 'የተያዙ ተራዎች (ወደ መጨረሻ)'),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        AsyncValueWidget<List<ClaimRequest>>(
          value: reserved,
          data: (list) => list.isEmpty
              ? Text(tr.tr('No reserved positions.', 'ምንም የተያዘ ተራ የለም።'))
              : Column(
                  children: list
                      .map((c) => Card(
                            child: ListTile(
                              title: Text(c.member?.user?.fullName ?? 'Member'),
                              subtitle: Text('${tr.tr('Order', 'ተራ')} #${c.reservationOrder ?? '-'} • ${tr.tr('Reserved Round', 'የተያዘ ዙር')} ${c.resolvedRound ?? '-'}'),
                              trailing: StatusBadge(c.status),
                            ),
                          ))
                      .toList(),
                ),
        ),
        const SizedBox(height: 16),
        Text(
          tr.tr('Draw & Claim History', 'የእጣ እና የይገባኛል ታሪክ'),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        AsyncValueWidget<List<Draw>>(
          value: history,
          data: (list) => list.isEmpty
              ? Text(tr.tr('No draws recorded yet.', 'እስካሁን ምንም እጣ አልተመዘገበም።'))
              : Column(
                  children: list.map((d) {
                    final winnerMember = ekub.members.where((m) => m.userId == d.winnerUserId).firstOrNull;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${tr.tr('Round', 'ዙር')} ${d.roundNumber}: ${d.winner?.fullName ?? 'User #${d.winnerUserId}'}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Text(Formatters.date(d.drawnAt), style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${tr.tr('Method', 'ዘዴ')}: ${d.drawMethod} • ${tr.tr('Pool', 'ተሳታፊ')}: ${d.eligiblePoolSnapshot.length} • ${tr.tr('Override', 'ያለክፍያ ፍቃድ')}: ${d.collectorOverride ? tr.tr('Yes', 'አዎ') : tr.tr('No', 'አይ')}${d.notes != null ? '\n${d.notes}' : ''}',
                            ),
                            if (d.payoutStatus != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text('${tr.tr('Payout', 'ክፍያ')}: ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  StatusBadge(d.payoutStatus!),
                                ],
                              ),
                            ] else if (winnerMember != null) ...[
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () => _recordGroupPayoutDialog(context, ref, winnerMember, d),
                                icon: const Icon(Icons.payments_outlined),
                                label: Text(tr.tr('Record Group Payout', 'የቡድን ክፍያ መዝግብ')),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 16),
        Text(
          tr.tr('Exception Decisions', 'ልዩ ውሳኔዎች'),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        AsyncValueWidget<List<ClaimRequest>>(
          value: exceptions,
          data: (list) => list.isEmpty
              ? Text(tr.tr('No decided claim exceptions yet.', 'እስካሁን የተወሰነ ልዩ ጥያቄ የለም።'))
              : Column(
                  children: list
                      .map((c) => Card(
                            child: ListTile(
                              title: Text('${c.member?.user?.fullName ?? 'Member'} • ${c.requestType}'),
                              subtitle: Text(c.collectorDecisionReason ?? (c.resolvedRound != null ? '${tr.tr('Resolved Round', 'የተወሰነ ዙር')} ${c.resolvedRound}' : tr.tr('Decided', 'ተወስኗል'))),
                              trailing: StatusBadge(c.status),
                            ),
                          ))
                      .toList(),
                ),
        ),
      ],
    );
  }

  Future<void> _recordGroupPayoutDialog(BuildContext context, WidgetRef ref, EkubMember member, Draw draw) async {
    final amountCtrl = TextEditingController();
    final methodCtrl = TextEditingController(text: 'CBE');
    final refCtrl = TextEditingController();
    File? slip;
    String? dialogError;
    bool saving = false;
    final s = ref.read(stringsProvider);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('${s.tr('Record Group Claim Payout (Round', 'የቡድን ክፍያ መዝግብ (ዙር')} ${draw.roundNumber})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogErrorBanner(dialogError),
                TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.tr('Amount Paid (ETB)', 'የተከፈለ መጠን (ብር)'))),
                const SizedBox(height: 10),
                TextField(controller: methodCtrl, decoration: InputDecoration(labelText: s.tr('Payment Method', 'የክፍያ ዘዴ'))),
                const SizedBox(height: 10),
                TextField(controller: refCtrl, decoration: InputDecoration(labelText: s.tr('Transaction Ref (optional)', 'የግብይት መለያ (አማራጭ)'))),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await ImageHelper.pickAndCompress();
                    if (f != null) setState(() => slip = f);
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(slip == null ? s.tr('Attach Payment Slip', 'የክፍያ ደረሰኝ አያይዝ') : s.tr('Slip Selected', 'ደረሰኝ ተመርጧል')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit', 'አስገባ'),
              onPressed: () async {
                if (slip == null) {
                  setState(() => dialogError = s.tr('Please attach a payment slip.', 'እባክዎ የክፍያ ደረሰኝ ያያይዙ።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).recordPayout(
                        membershipId: member.id,
                        payoutType: 'GROUP_CLAIM',
                        amount: amountCtrl.text.trim(),
                        paidAt: DateTime.now().toIso8601String(),
                        paymentMethod: methodCtrl.text.trim(),
                        transactionRef: refCtrl.text.trim(),
                        drawId: draw.id,
                        slipFile: slip!,
                      );
                  ref.invalidate(collectorDrawHistoryProvider(ekub.id));
                  ref.invalidate(collectorDashboardProvider);
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.tr('Group payout recorded; awaiting recipient confirmation.', 'የቡድን ክፍያ ተመዝግቧል፤ የተቀባዩን ማረጋገጫ በመጠበቅ ላይ።'))),
                    );
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    setState(() {
                      dialogError = e.toString();
                      saving = false;
                    });
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
