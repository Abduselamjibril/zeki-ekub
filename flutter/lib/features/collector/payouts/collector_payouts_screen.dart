import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/image_helper.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/zoomable_image_dialog.dart';
import '../../../shared/models/payout.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../dashboard/collector_dashboard_screen.dart';

final collectorPayoutsByStatusProvider = FutureProvider.autoDispose.family<List<Payout>, String>((ref, status) {
  return ref.watch(ekubRepositoryProvider).fetchCollectorPayouts(status: status);
});

class CollectorPayoutsScreen extends ConsumerWidget {
  const CollectorPayoutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.payoutsAndDisputes),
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
              Tab(text: s.awaitingConfirmation),
              Tab(text: s.disputedTab),
              Tab(text: s.resolutionRecordedTab),
              Tab(text: s.confirmedTab),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PayoutListTab(status: 'AWAITING_RECIPIENT_CONFIRMATION'),
            _PayoutListTab(status: 'DISPUTED'),
            _PayoutListTab(status: 'RESOLUTION_RECORDED'),
            _PayoutListTab(status: 'CONFIRMED'),
          ],
        ),
      ),
    );
  }
}

class _PayoutListTab extends ConsumerWidget {
  const _PayoutListTab({required this.status});

  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payouts = ref.watch(collectorPayoutsByStatusProvider(status));
    final s = ref.watch(stringsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(collectorPayoutsByStatusProvider(status)),
      child: AsyncValueWidget<List<Payout>>(
        value: payouts,
        onRetry: () => ref.invalidate(collectorPayoutsByStatusProvider(status)),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(s.tr('No payouts in this state.', 'በዚህ ሁኔታ ውስጥ ምንም ክፍያዎች የሉም።')));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final p = list[i];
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
                              '${p.recipient?.fullName ?? s.tr('Recipient', 'ተቀባይ')} • ${p.payoutType}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          StatusBadge(p.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${p.ekub?.name ?? ''} • ${Formatters.money(p.amount)} • ${s.tr('Paid', 'የተከፈለበት')} ${Formatters.date(p.paidAt)}'),
                      if (p.events.isNotEmpty) ...[
                        const SizedBox(height: 6),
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
                                apiPath: '/collector/payouts/${p.id}/slip',
                              ),
                              icon: const Icon(Icons.zoom_in),
                              label: Text(s.tr('View Slip', 'ደረሰኝ ይመልከቱ')),
                            ),
                          if (p.status == 'DISPUTED')
                            FilledButton(
                              onPressed: () => _resolveDialog(context, ref, p.id),
                              child: Text(s.tr('Record Resolution', 'መፍትሄ መዝግብ')),
                            ),
                          if ((p.status == 'DISPUTED' || p.status == 'RESOLUTION_RECORDED') && !p.hasBeenCorrected)
                            OutlinedButton(
                              onPressed: () => _correctDialog(context, ref, p),
                              child: Text(s.tr('Correct & Resubmit', 'አስተካክልና እንደገና ላክ')),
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

  Future<void> _resolveDialog(BuildContext context, WidgetRef ref, int payoutId) async {
    final s = ref.read(stringsProvider);
    final resCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Record Dispute Resolution', 'የክርክር መፍትሄ መዝግብ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              TextField(controller: resCtrl, maxLines: 3, decoration: InputDecoration(labelText: s.tr('Resolution Note', 'የመፍትሄ ማስታወሻ'))),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Saving...', 'በማስቀመጥ ላይ...') : s.tr('Save Resolution', 'መፍትሄ አስቀምጥ'),
              onPressed: () async {
                if (resCtrl.text.trim().length < 3) {
                  setState(() => dialogError = s.tr('Enter at least 3 characters for the resolution note.', 'ለመፍትሄ ማስታወሻው ቢያንስ 3 ፊደላት ያስገቡ።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).resolvePayout(payoutId, resCtrl.text.trim());
                  ref.invalidate(collectorPayoutsByStatusProvider('DISPUTED'));
                  ref.invalidate(collectorPayoutsByStatusProvider('RESOLUTION_RECORDED'));
                  ref.invalidate(collectorDashboardProvider);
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

  Future<void> _correctDialog(BuildContext context, WidgetRef ref, Payout p) async {
    final s = ref.read(stringsProvider);
    final resCtrl = TextEditingController();
    final amountCtrl = TextEditingController(text: p.amount);
    File? slip;
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(s.tr('Record Corrected Payout', 'የተስተካከለ ክፍያ መዝግብ')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DialogErrorBanner(dialogError),
              TextField(controller: resCtrl, decoration: InputDecoration(labelText: s.tr('Resolution / Correction Note', 'የመፍትሄ / የማስተካከያ ማስታወሻ'))),
              const SizedBox(height: 10),
              TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.tr('Corrected Amount', 'የተስተካከለ መጠን'))),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await ImageHelper.pickAndCompress();
                  if (f != null) setState(() => slip = f);
                },
                icon: const Icon(Icons.upload_file),
                label: Text(slip == null ? s.tr('Attach New Slip', 'አዲስ ደረሰኝ አያይዝ') : s.tr('Slip Selected', 'ደረሰኝ ተመርጧል')),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit Correction', 'ማስተካከያ አስገባ'),
              onPressed: () async {
                if (resCtrl.text.trim().length < 3) {
                  setState(() => dialogError = s.tr('Enter at least 3 characters for the correction note.', 'ለማስተካከያ ማስታወሻው ቢያንስ 3 ፊደላት ያስገቡ።'));
                  return;
                }
                if (slip == null) {
                  setState(() => dialogError = s.tr('Please attach the new payment slip.', 'እባክዎ አዲሱን የክፍያ ደረሰኝ ያያይዙ።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).correctPayout(
                        payoutId: p.id,
                        resolution: resCtrl.text.trim(),
                        amount: amountCtrl.text.trim(),
                        paidAt: DateTime.now().toIso8601String(),
                        slipFile: slip!,
                      );
                  ref.invalidate(collectorPayoutsByStatusProvider('DISPUTED'));
                  ref.invalidate(collectorPayoutsByStatusProvider('RESOLUTION_RECORDED'));
                  ref.invalidate(collectorPayoutsByStatusProvider('AWAITING_RECIPIENT_CONFIRMATION'));
                  ref.invalidate(collectorDashboardProvider);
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
