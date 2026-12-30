import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/credit_request.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/repositories/ekub_repository.dart';

final memberCreditRequestsProvider = FutureProvider.autoDispose<List<CreditRequest>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchMemberCreditRequests();
});

class MemberCreditScreen extends ConsumerWidget {
  const MemberCreditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final credits = ref.watch(memberCreditRequestsProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.creditRequests),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _requestCreditDialog(context, ref),
        icon: const Icon(Icons.add),
        label: Text(s.requestEarlyCredit),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(memberCreditRequestsProvider),
        child: AsyncValueWidget<List<CreditRequest>>(
          value: credits,
          onRetry: () => ref.invalidate(memberCreditRequestsProvider),
          data: (list) {
            if (list.isEmpty) {
              return Center(child: Text(s.tr('No credit requests yet.', 'እስካሁን ምንም የብድር ጥያቄ የለም።')));
            }
            return ListView.builder(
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
                                cr.ekub?.name ?? '${s.tr('Individual Ekub', 'የግል እቁብ')} #${cr.ekubId}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            StatusBadge(cr.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${s.tr('Origin', 'ምንጭ')}: ${cr.origin} • ${s.tr('Your Consent', 'የእርስዎ ፈቃድ')}: ${cr.memberApprovalStatus}'),
                        if (cr.memberNote != null && cr.memberNote!.isNotEmpty) Text('${s.tr('Note', 'ማስታወሻ')}: ${cr.memberNote}'),
                        if (cr.decisionReason != null && cr.decisionReason!.isNotEmpty)
                          Text('${s.tr('Collector Note', 'የሰብሳቢ ማስታወሻ')}: ${cr.decisionReason}'),
                        if (cr.status == 'PENDING_MEMBER_APPROVAL') ...[
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: () async {
                              try {
                                await ref.read(ekubRepositoryProvider).memberApproveCreditRequest(cr.id);
                                ref.invalidate(memberCreditRequestsProvider);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                }
                              }
                            },
                            icon: const Icon(Icons.check),
                            label: Text(s.tr('Confirm In-Person Request', 'በአካል የቀረበ ጥያቄን አረጋግጥ')),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _requestCreditDialog(BuildContext context, WidgetRef ref) async {
    final s = ref.read(stringsProvider);
    final repo = ref.read(ekubRepositoryProvider);
    List<Ekub> individualEkubs = [];
    try {
      final items = await repo.fetchMemberDashboard();
      individualEkubs = items
          .map((e) => Ekub.fromJson(e['ekub'] as Map<String, dynamic>))
          .where((e) => e.isIndividual && e.status == 'ACTIVE')
          .toList();
    } catch (_) {}

    if (!context.mounted) return;
    if (individualEkubs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.tr('You have no active individual savings & credit Ekubs.', 'ምንም ንቁ የግል ቁጠባና ብድር እቁብ የለዎትም።'))),
      );
      return;
    }

    int selectedEkubId = individualEkubs.first.id;
    final noteCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Request Early Credit', 'ቀድሞ ብድር ጠይቅ')),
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
                onChanged: (v) => setState(() => selectedEkubId = v),
              ),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: InputDecoration(labelText: s.tr('Reason / Note (optional)', 'ምክንያት / ማስታወሻ (አማራጭ)'))),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit', 'አስገባ'),
              onPressed: () async {
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await repo.memberRequestCredit(
                    selectedEkubId,
                    note: noteCtrl.text.trim(),
                  );
                  ref.invalidate(memberCreditRequestsProvider);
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
