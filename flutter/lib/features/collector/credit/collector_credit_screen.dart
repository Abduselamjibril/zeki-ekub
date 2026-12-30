import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/image_helper.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/credit_request.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/models/ekub_member.dart';
import '../../../shared/repositories/ekub_repository.dart';

final collectorCreditRequestsProvider = FutureProvider.autoDispose<List<CreditRequest>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchCollectorCreditRequests();
});

final collectorCreditLedgerProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchCreditLedger();
});

class CollectorCreditScreen extends ConsumerWidget {
  const CollectorCreditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(collectorCreditRequestsProvider);
    final ledger = ref.watch(collectorCreditLedgerProvider);
    final s = ref.watch(stringsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.individualCredit),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(child: LanguageToggleChip(onAppBar: true)),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            tabs: [
              Tab(text: s.creditRequestsTab),
              Tab(text: s.activeCreditLedgerTab),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _createInPersonRequest(context, ref),
          icon: const Icon(Icons.add_card),
          label: Text(s.inPersonRequest),
        ),
        body: TabBarView(
          children: [
            RefreshIndicator(
              onRefresh: () async => ref.invalidate(collectorCreditRequestsProvider),
              child: AsyncValueWidget<List<CreditRequest>>(
                value: requests,
                data: (list) => list.isEmpty
                    ? Center(child: Text(s.tr('No credit requests.', 'ምንም የብድር ጥያቄዎች የሉም።')))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final cr = list[i];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${cr.member?.user?.fullName ?? s.tr('Member', 'አባል')} • ${cr.ekub?.name ?? ''}',
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      StatusBadge(cr.status),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text('${s.tr('Origin', 'ምንጭ')}: ${cr.origin} • ${s.tr('Member Consent', 'የአባል ፈቃድ')}: ${cr.memberApprovalStatus}'),
                                  if (cr.memberNote != null && cr.memberNote!.isNotEmpty) Text('${s.tr('Note', 'ማስታወሻ')}: ${cr.memberNote}'),
                                  if (cr.decisionReason != null && cr.decisionReason!.isNotEmpty)
                                    Text('${s.tr('Decision Reason', 'የውሳኔ ምክንያት')}: ${cr.decisionReason}'),
                                  if (cr.status == 'PENDING_COLLECTOR_DECISION') ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        FilledButton(
                                          onPressed: () async {
                                            await ref.read(ekubRepositoryProvider).decideCreditRequest(cr.id, decision: 'APPROVE');
                                            ref.invalidate(collectorCreditRequestsProvider);
                                          },
                                          child: Text(s.tr('Approve', 'አጽድቅ')),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          onPressed: () => _rejectDialog(context, ref, cr.id),
                                          child: Text(s.tr('Reject', 'ውድቅ አድርግ')),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (cr.status == 'APPROVED') ...[
                                    const SizedBox(height: 10),
                                    FilledButton.icon(
                                      onPressed: () => _disburseDialog(context, ref, cr),
                                      icon: const Icon(Icons.upload_file),
                                      label: Text(s.tr('Record Disbursement Payout', 'የብድር ክፍያ መዝግብ')),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            RefreshIndicator(
              onRefresh: () async => ref.invalidate(collectorCreditLedgerProvider),
              child: AsyncValueWidget<List<Map<String, dynamic>>>(
                value: ledger,
                data: (list) => list.isEmpty
                    ? Center(child: Text(s.tr('No active credit balances.', 'ምንም ንቁ የብድር ቀሪ ሂሳብ የለም።')))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final row = list[i];
                          final member = row['member'] as Map<String, dynamic>?;
                          final ekub = row['ekub'] as Map<String, dynamic>?;
                          return Card(
                            child: ListTile(
                              title: Text('${member?['full_name'] ?? s.tr('Member', 'አባል')} • ${ekub?['name'] ?? ''}'),
                              subtitle: Text(
                                '${s.tr('Disbursed', 'የተሰጠ')}: ${Formatters.money(row['credit_amount'])} • ${s.tr('Remaining', 'ቀሪ')}: ${row['remaining_instalments']} ${s.tr('instalments', 'ክፍያዎች')}',
                              ),
                              trailing: Text(
                                Formatters.money(row['remaining_repayment_amount']),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createInPersonRequest(BuildContext context, WidgetRef ref) async {
    final s = ref.read(stringsProvider);
    final repo = ref.read(ekubRepositoryProvider);
    List<Ekub> individualEkubs = [];
    try {
      final all = await repo.fetchCollectorEkubs();
      individualEkubs = all.where((e) => e.isIndividual && e.status == 'ACTIVE').toList();
    } catch (_) {}

    if (!context.mounted) return;
    if (individualEkubs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.tr('No active individual savings & credit Ekubs found.', 'ምንም ንቁ የግል ቁጠባና ብድር እቁቦች አልተገኙም።'))),
      );
      return;
    }

    int selectedEkubId = individualEkubs.first.id;
    List<EkubMember> members = [];
    int? selectedMemberUserId;
    try {
      final detail = await repo.fetchCollectorEkubDetail(selectedEkubId);
      members = detail.members;
      selectedMemberUserId = members.firstOrNull?.userId;
    } catch (_) {}

    if (!context.mounted) return;
    final noteCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Enter In-Person / Phone Credit Request', 'በአካል / በስልክ የቀረበ የብድር ጥያቄ አስገባ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              AppDropdownField<int>(
                label: s.tr('Individual Ekub', 'የግል እቁብ'),
                value: selectedEkubId,
                options: individualEkubs
                    .map((e) => AppDropdownOption<int>(value: e.id, label: e.name))
                    .toList(),
                onChanged: (v) async {
                  setState(() {
                    selectedEkubId = v;
                    members = [];
                    selectedMemberUserId = null;
                  });
                  try {
                    final detail = await repo.fetchCollectorEkubDetail(v);
                    if (ctx.mounted) {
                      setState(() {
                        members = detail.members;
                        selectedMemberUserId = members.firstOrNull?.userId;
                      });
                    }
                  } catch (_) {}
                },
              ),
              const SizedBox(height: 10),
              if (members.isNotEmpty)
                AppDropdownField<int>(
                  label: s.tr('Member', 'አባል'),
                  value: selectedMemberUserId,
                  options: members
                      .map((m) => AppDropdownOption<int>(
                            value: m.userId,
                            label: m.user != null
                                ? '${m.user!.fullName} (${m.user!.phoneNumber})'
                                : '${s.tr('Member', 'አባል')} #${m.userId}',
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => selectedMemberUserId = v),
                ),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: InputDecoration(labelText: s.tr('Note (optional)', 'ማስታወሻ (አማራጭ)'))),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit for Member Consent', 'ለአባል ፈቃድ ላክ'),
              onPressed: () async {
                if (selectedMemberUserId == null) {
                  setState(() => dialogError = s.tr('No member enrolled in the selected Ekub.', 'በተመረጠው እቁብ ውስጥ የተመዘገበ አባል የለም።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await repo.collectorCreateCreditRequest(
                    selectedEkubId,
                    selectedMemberUserId!,
                    note: noteCtrl.text.trim(),
                  );
                  ref.invalidate(collectorCreditRequestsProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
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

  Future<void> _rejectDialog(BuildContext context, WidgetRef ref, int id) async {
    final s = ref.read(stringsProvider);
    final reasonCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.tr('Reject Credit Request', 'የብድር ጥያቄን ውድቅ አድርግ')),
        content: TextField(controller: reasonCtrl, decoration: InputDecoration(labelText: s.tr('Rejection Reason (required)', 'የውድቅ ምክንያት (ግዴታ)'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
          FilledButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().length < 3) return;
              await ref.read(ekubRepositoryProvider).decideCreditRequest(id, decision: 'REJECT', reason: reasonCtrl.text.trim());
              ref.invalidate(collectorCreditRequestsProvider);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(s.tr('Reject', 'ውድቅ አድርግ')),
          ),
        ],
      ),
    );
  }

  Future<void> _disburseDialog(BuildContext context, WidgetRef ref, CreditRequest cr) async {
    final s = ref.read(stringsProvider);
    final amountCtrl = TextEditingController();
    final methodCtrl = TextEditingController(text: 'CASH');
    File? slip;
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Record Early Credit Disbursement', 'የቀድሞ ብድር ክፍያ መዝግብ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.tr('Disbursed Amount (ETB)', 'የተሰጠ የብድር መጠን (ብር)'))),
              const SizedBox(height: 10),
              TextField(controller: methodCtrl, decoration: InputDecoration(labelText: s.tr('Method', 'ዘዴ'))),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await ImageHelper.pickAndCompress();
                  if (f != null) setState(() => slip = f);
                },
                icon: const Icon(Icons.upload_file),
                label: Text(slip == null ? s.tr('Attach Slip (required)', 'ደረሰኝ አያይዝ (ግዴታ)') : s.tr('Slip Selected', 'ደረሰኝ ተመርጧል')),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Saving...', 'በማስቀመጥ ላይ...') : s.tr('Record Payout', 'ክፍያ መዝግብ'),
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
                        membershipId: cr.ekubMemberId,
                        payoutType: 'EARLY_CREDIT',
                        amount: amountCtrl.text.trim(),
                        paidAt: DateTime.now().toIso8601String(),
                        paymentMethod: methodCtrl.text.trim(),
                        creditRequestId: cr.id,
                        slipFile: slip!,
                      );
                  ref.invalidate(collectorCreditRequestsProvider);
                  ref.invalidate(collectorCreditLedgerProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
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
