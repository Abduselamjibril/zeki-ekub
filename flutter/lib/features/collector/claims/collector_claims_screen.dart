import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/claim_request.dart';
import '../../../shared/repositories/ekub_repository.dart';

final collectorClaimsProvider = FutureProvider.autoDispose<List<ClaimRequest>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchCollectorClaimRequests();
});

class CollectorClaimsScreen extends ConsumerWidget {
  const CollectorClaimsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(collectorClaimsProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.specialClaims),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(collectorClaimsProvider),
        child: AsyncValueWidget<List<ClaimRequest>>(
          value: claims,
          onRetry: () => ref.invalidate(collectorClaimsProvider),
          data: (list) {
            if (list.isEmpty) {
              return Center(child: Text(s.tr('No claim requests found.', 'ምንም የይገባኛል ጥያቄዎች አልተገኙም።')));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final c = list[i];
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
                                '${c.member?.user?.fullName ?? s.tr('Member', 'አባል')} • ${c.ekub?.name ?? s.tr('Ekub', 'እቁብ')}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            StatusBadge(c.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${s.tr('Type', 'ዓይነት')}: ${c.requestType}${c.requestedRound != null ? ' (${s.tr('Round', 'ዙር')} ${c.requestedRound})' : ''}'),
                        if (c.resolvedRound != null) Text('${s.tr('Resolved Round', 'የተወሰነ ዙር')}: ${c.resolvedRound}'),
                        if (c.reservationOrder != null) Text('${s.tr('Reservation Order', 'የተያዘ ተራ')}: #${c.reservationOrder}'),
                        if (c.memberNote != null && c.memberNote!.isNotEmpty) Text('${s.tr('Note', 'ማስታወሻ')}: ${c.memberNote}'),
                        if (c.collectorDecisionReason != null && c.collectorDecisionReason!.isNotEmpty)
                          Text('${s.tr('Decision Reason', 'የውሳኔ ምክንያት')}: ${c.collectorDecisionReason}'),
                        if (c.responses.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(s.tr('Member Responses:', 'የአባላት ምላሾች:'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                          ...c.responses.map((r) => Text(
                                '• ${r.user?.fullName ?? s.tr('Member', 'አባል')}: ${r.response}${r.comment != null ? ' (${r.comment})' : ''}',
                                style: const TextStyle(fontSize: 12),
                              )),
                        ],
                        if (c.status == 'PENDING_COLLECTOR_DECISION') ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                onPressed: () => _approve(context, ref, c),
                                child: Text(s.tr('Approve', 'አጽድቅ')),
                              ),
                              OutlinedButton(
                                onPressed: () => _reject(context, ref, c.id),
                                child: Text(s.tr('Reject', 'ውድቅ አድርግ')),
                              ),
                            ],
                          ),
                        ],
                        if (c.status == 'DRAW_REQUIRED') ...[
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: () => _runDisputedDraw(context, ref, c),
                            icon: const Icon(Icons.casino),
                            label: Text('${s.tr('Run Disputed Draw', 'የክርክር እጣ አውጣ')} (${c.resolutionMethod ?? 'POOL'})'),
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

  Future<void> _approve(BuildContext context, WidgetRef ref, ClaimRequest c) async {
    final s = ref.read(stringsProvider);
    String? resolutionMethod;
    if (c.requestType == 'SPECIFIC_ROUND' && c.hasDisagreement) {
      resolutionMethod = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(s.tr('Proposal Disputed — Choose Draw Pool', 'ሀሳቡ ተቃውሞ ገጥሞታል — የእጣ ቡድን ይምረጡ')),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'ALL_ELIGIBLE'),
              child: Text(s.tr('All Eligible Paid Members', 'ሁሉም ብቁ የከፈሉ አባላት')),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'REQUESTERS_ONLY'),
              child: Text(s.tr('Only Members Requesting This Round', 'ይህን ዙር የጠየቁ አባላት ብቻ')),
            ),
          ],
        ),
      );
      if (resolutionMethod == null) return;
    }

    try {
      await ref.read(ekubRepositoryProvider).decideClaimRequest(
            c.id,
            decision: 'APPROVE',
            resolutionMethod: resolutionMethod,
          );
      ref.invalidate(collectorClaimsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _reject(BuildContext context, WidgetRef ref, int id) async {
    final s = ref.read(stringsProvider);
    final reasonCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Reject Claim Request', 'የይገባኛል ጥያቄን ውድቅ አድርግ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: InputDecoration(labelText: s.tr('Rejection Reason (required)', 'የውድቅ ምክንያት (ግዴታ)')),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Rejecting...', 'በመሰረዝ ላይ...') : s.tr('Reject', 'ውድቅ አድርግ'),
              onPressed: () async {
                if (reasonCtrl.text.trim().length < 3) {
                  setState(() => dialogError = s.tr('Enter at least 3 characters for the rejection reason.', 'ለውድቅ ምክንያቱ ቢያንስ 3 ፊደላት ያስገቡ።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).decideClaimRequest(
                        id,
                        decision: 'REJECT',
                        reason: reasonCtrl.text.trim(),
                      );
                  ref.invalidate(collectorClaimsProvider);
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

  Future<void> _runDisputedDraw(BuildContext context, WidgetRef ref, ClaimRequest c) async {
    final s = ref.read(stringsProvider);
    bool overrideUnpaid = false;
    String? dialogError;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Run Disputed Round Draw', 'የክርክር ዙር እጣ አውጣ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              Text('${s.tr('Pool', 'ቡድን')}: ${c.resolutionMethod} • ${s.tr('Round', 'ዙር')} ${c.resolvedRound ?? c.requestedRound}'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.tr('Override unpaid members', 'ያልከፈሉ አባላትን እለፍ')),
                value: overrideUnpaid,
                onChanged: saving ? null : (v) => setState(() => overrideUnpaid = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Running...', 'በማውጣት ላይ...') : s.tr('Run Automatic Draw', 'ራስ-ሰር እጣ አውጣ'),
              onPressed: () async {
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).runDisputedClaimDraw(
                        c.id,
                        drawMethod: 'AUTOMATIC',
                        overrideUnpaid: overrideUnpaid,
                      );
                  ref.invalidate(collectorClaimsProvider);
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
