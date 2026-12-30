import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/zoomable_image_dialog.dart';
import '../../../shared/models/payout.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../dashboard/member_home_screen.dart';

class MemberPayoutsScreen extends ConsumerWidget {
  const MemberPayoutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(memberDashboardProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.myPayouts),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(memberDashboardProvider),
        child: AsyncValueWidget<List<Map<String, dynamic>>>(
          value: dash,
          onRetry: () => ref.invalidate(memberDashboardProvider),
          data: (items) {
            final payouts = <Payout>[];
            for (final item in items) {
              final raw = item['payouts'] as List? ?? [];
              payouts.addAll(raw.map((e) => Payout.fromJson(e as Map<String, dynamic>)));
            }

            if (payouts.isEmpty) {
              return Center(child: Text(s.tr('No payouts recorded for you yet.', 'እስካሁን ለእርስዎ የተመዘገበ ክፍያ የለም።')));
            }

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: payouts.length,
              itemBuilder: (_, i) {
                final p = payouts[i];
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
                                '${p.payoutType} • ${Formatters.money(p.amount)}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ),
                            StatusBadge(p.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${s.tr('Paid Date', 'የተከፈለበት ቀን')}: ${Formatters.date(p.paidAt)}${p.paymentMethod != null ? ' • ${p.paymentMethod}' : ''}'),
                        if (p.transactionRef != null) Text('${s.tr('Ref', 'መለያ')}: ${p.transactionRef}'),
                        if (p.hasBeenCorrected)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              s.tr('Replaced by a corrected payout record above.', 'ከላይ በተስተካከለው የክፍያ መዝገብ ተተክቷል።'),
                              style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                            ),
                          )
                        else if (p.status != 'CONFIRMED')
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              s.tr('This payout is not settled until you confirm receipt.', 'መቀበልዎን እስኪያረጋግጡ ድረስ ይህ ክፍያ አይጠናቀቅም።'),
                              style: const TextStyle(fontSize: 12, color: Colors.orange),
                            ),
                          ),
                        if (p.events.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          ...p.events.map((e) => Text(
                                '• ${e.eventType}${e.reasonOrResolution != null ? ': ${e.reasonOrResolution}' : ''}',
                                style: const TextStyle(fontSize: 12),
                              )),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (p.hasSlip)
                              OutlinedButton.icon(
                                onPressed: () => ZoomableImageDialog.show(
                                  context,
                                  title: s.tr('Payout Slip', 'የክፍያ ደረሰኝ'),
                                  apiPath: '/member/payouts/${p.id}/slip',
                                ),
                                icon: const Icon(Icons.zoom_in),
                                label: Text(s.tr('Inspect Slip', 'ደረሰኝ ይመልከቱ')),
                              ),
                            if (p.canConfirm)
                              FilledButton(
                                onPressed: () async {
                                  try {
                                    await ref.read(ekubRepositoryProvider).confirmPayout(p.id);
                                    ref.invalidate(memberDashboardProvider);
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                    }
                                  }
                                },
                                child: Text(s.tr('Confirm Received', 'መቀበሌን አረጋግጥ')),
                              ),
                            if (p.canDispute)
                              OutlinedButton(
                                onPressed: () => _disputeDialog(context, ref, p.id),
                                child: Text(s.tr('Dispute', 'ክርክር አቅርብ')),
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
      ),
    );
  }

  Future<void> _disputeDialog(BuildContext context, WidgetRef ref, int payoutId) async {
    final s = ref.read(stringsProvider);
    final reasonCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Dispute Payout', 'በክፍያው ላይ ክርክር አቅርብ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: InputDecoration(labelText: s.tr('Dispute Reason (required)', 'የክርክር ምክንያት (ግዴታ)')),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit Dispute', 'ክርክር አስገባ'),
              onPressed: () async {
                if (reasonCtrl.text.trim().length < 3) {
                  setState(() => dialogError = s.tr('Enter at least 3 characters for the dispute reason.', 'ለክርክር ምክንያቱ ቢያንስ 3 ፊደላት ያስገቡ።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).disputePayout(payoutId, reasonCtrl.text.trim());
                  ref.invalidate(memberDashboardProvider);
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
