import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/claim_request.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/repositories/ekub_repository.dart';

final memberClaimsProvider = FutureProvider.autoDispose<({List<ClaimRequest> myRequests, List<ClaimRequest> openProposals})>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchMemberClaims();
});

class MemberClaimsScreen extends ConsumerWidget {
  const MemberClaimsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claimsAsync = ref.watch(memberClaimsProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.claimProposals),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newRequestDialog(context, ref),
        icon: const Icon(Icons.add),
        label: Text(s.requestArrangement),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(memberClaimsProvider),
        child: AsyncValueWidget(
          value: claimsAsync,
          onRetry: () => ref.invalidate(memberClaimsProvider),
          data: (data) => ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
            children: [
              Text(s.tr('Open Group Proposals', 'ክፍት የቡድን ሀሳቦች'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              if (data.openProposals.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(s.tr('No open specific-round proposals from other members.', 'ከሌሎች አባላት የቀረበ ክፍት የተወሰነ ዙር ሀሳብ የለም።')),
                ),
              ...data.openProposals.map((p) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${p.member?.user?.fullName ?? s.tr('Member', 'አባል')} ${s.tr('requests Round', 'ዙር ይጠይቃል')} ${p.requestedRound ?? '-'} (${p.ekub?.name ?? ''})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (p.memberNote != null && p.memberNote!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(p.memberNote!),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () => _respond(context, ref, p.id, 'DISAGREE'),
                                child: Text(s.tr('Disagree', 'አልስማማም')),
                              ),
                              OutlinedButton(
                                onPressed: () => _respond(context, ref, p.id, 'INTERESTED'),
                                child: Text(s.tr('Also Interested', 'እኔም ፍላጎት አለኝ')),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _respond(context, ref, p.id, 'NO_OBJECTION'),
                                child: Text(s.tr('No Objection', 'ተቃውሞ የለኝም')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )),
              const SizedBox(height: 16),
              Text(s.tr('My Claim Requests & Decisions', 'የእኔ የይገባኛል ጥያቄዎችና ውሳኔዎች'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              if (data.myRequests.isEmpty) Text(s.tr('You have not submitted any claim requests.', 'ምንም የይገባኛል ጥያቄ አላስገቡም።')),
              ...data.myRequests.map((r) => Card(
                    child: ListTile(
                      title: Text('${r.requestType}${r.requestedRound != null ? ' (${s.tr('Round', 'ዙር')} ${r.requestedRound})' : ''} • ${r.ekub?.name ?? ''}'),
                      subtitle: Text(
                        '${r.resolvedRound != null ? '${s.tr('Assigned Round', 'የተመደበ ዙር')} ${r.resolvedRound}\n' : ''}${r.collectorDecisionReason ?? s.tr('Waiting for collector decision', 'የሰብሳቢ ውሳኔ በመጠበቅ ላይ')}',
                      ),
                      trailing: StatusBadge(r.status),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _respond(BuildContext context, WidgetRef ref, int claimId, String response) async {
    final s = ref.read(stringsProvider);
    try {
      await ref.read(ekubRepositoryProvider).respondToClaimProposal(claimId, response: response);
      ref.invalidate(memberClaimsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${s.tr('Recorded', 'ተመዝግቧል')}: $response')));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _newRequestDialog(BuildContext context, WidgetRef ref) async {
    final s = ref.read(stringsProvider);
    final repo = ref.read(ekubRepositoryProvider);
    List<Ekub> groupEkubs = [];
    try {
      final items = await repo.fetchMemberDashboard();
      groupEkubs = items
          .map((e) => Ekub.fromJson(e['ekub'] as Map<String, dynamic>))
          .where((e) => e.isGroup && e.status == 'ACTIVE')
          .toList();
    } catch (_) {}

    if (!context.mounted) return;
    if (groupEkubs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.tr('You have no active group rotating Ekubs.', 'ምንም ንቁ የቡድን ተዘዋዋሪ እቁብ የለዎትም።'))),
      );
      return;
    }

    int selectedEkubId = groupEkubs.first.id;
    final roundCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String type = 'SPECIFIC_ROUND';
    String? deferHint;
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Request Claim Arrangement', 'የይገባኛል ጥያቄ አስገባ')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogErrorBanner(dialogError),
                AppDropdownField<int>(
                  label: s.tr('Group Ekub', 'የቡድን እቁብ'),
                  value: selectedEkubId,
                  options: groupEkubs
                      .map((e) => AppDropdownOption<int>(value: e.id, label: e.name))
                      .toList(),
                  onChanged: (v) async {
                    setState(() => selectedEkubId = v);
                    if (type == 'DEFER_LAST') {
                      try {
                        final opt = await repo.fetchClaimOptions(v);
                        if (ctx.mounted) setState(() => deferHint = opt['message']?.toString());
                      } catch (_) {}
                    }
                  },
                ),
                const SizedBox(height: 10),
                AppDropdownField<String>(
                  label: s.tr('Request Type', 'የጥያቄ ዓይነት'),
                  value: type,
                  options: [
                    AppDropdownOption(value: 'SPECIFIC_ROUND', label: s.tr('Request Specific Round', 'የተወሰነ ዙር ጠይቅ')),
                    AppDropdownOption(value: 'SKIP_ROUND', label: s.tr('Skip This Draw Round', 'ይህን የእጣ ዙር ዝለል')),
                    AppDropdownOption(value: 'DEFER_LAST', label: s.tr('Defer to Last Available Round', 'ወደ መጨረሻው ዙር አዘግይ')),
                  ],
                  onChanged: (v) async {
                    setState(() => type = v);
                    if (v == 'DEFER_LAST') {
                      try {
                        final opt = await repo.fetchClaimOptions(selectedEkubId);
                        if (ctx.mounted) setState(() => deferHint = opt['message']?.toString());
                      } catch (_) {}
                    }
                  },
                ),
                if (deferHint != null && type == 'DEFER_LAST') ...[
                  const SizedBox(height: 8),
                  Text(deferHint!, style: const TextStyle(fontSize: 12, color: Colors.teal)),
                ],
                if (type != 'DEFER_LAST') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: roundCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: s.tr('Round Number', 'የዙር ቁጥር')),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(controller: noteCtrl, decoration: InputDecoration(labelText: s.tr('Reason / Note (optional)', 'ምክንያት / ማስታወሻ (አማራጭ)'))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit Request', 'ጥያቄ አስገባ'),
              onPressed: () async {
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await repo.submitClaimRequest(
                    selectedEkubId,
                    requestType: type,
                    requestedRound: type == 'DEFER_LAST' ? null : int.tryParse(roundCtrl.text.trim()),
                    note: noteCtrl.text.trim(),
                  );
                  ref.invalidate(memberClaimsProvider);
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
