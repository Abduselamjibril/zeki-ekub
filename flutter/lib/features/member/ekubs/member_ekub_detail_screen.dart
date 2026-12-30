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
import '../../../core/widgets/zoomable_image_dialog.dart';
import '../../../shared/models/draw.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/models/instalment.dart';
import '../../../shared/models/payment_submission.dart';
import '../../../shared/repositories/ekub_repository.dart';

final memberEkubDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, ekubId) {
  return ref.watch(ekubRepositoryProvider).fetchMemberEkubDetail(ekubId);
});

class MemberEkubDetailScreen extends ConsumerWidget {
  const MemberEkubDetailScreen({super.key, required this.ekubId});

  final int ekubId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(memberEkubDetailProvider(ekubId));
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.ekubDetails),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: AsyncValueWidget<Map<String, dynamic>>(
        value: detailAsync,
        onRetry: () => ref.invalidate(memberEkubDetailProvider(ekubId)),
        data: (data) {
          final ekub = Ekub.fromJson(data['ekub'] as Map<String, dynamic>);
          final instalments = (data['instalments'] as List? ?? [])
              .map((e) => Instalment.fromJson(e as Map<String, dynamic>))
              .toList();
          final submissions = (data['payment_submissions'] as List? ?? [])
              .map((e) => PaymentSubmission.fromJson(e as Map<String, dynamic>))
              .toList();
          final groupWinners = (data['group_winners'] as List? ?? [])
              .map((e) => Draw.fromJson(e as Map<String, dynamic>))
              .toList();

          return DefaultTabController(
            length: 3,
            child: Column(
              children: [
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(ekub.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            ),
                            StatusBadge(
                              ekub.maturityPayoutStatus == 'NOT_PAID' ? 'COMPLETED — PAYOUT UNPAID' : ekub.status,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.tr(
                            'Note: All scheduled instalments remain due regardless of draw skip or credit advance.',
                            'ማሳሰቢያ: ዕጣ ቢዘለልም ወይም ቀድሞ ብድር ቢወሰድም ሁሉም የታቀዱ ክፍያዎች በወቅቱ መከፈል አለባቸው።',
                          ),
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                ),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: s.instalmentsTab),
                    Tab(text: s.submissionsTab),
                    Tab(text: s.groupWinnersTab),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: instalments.length,
                        itemBuilder: (_, i) {
                          final inst = instalments[i];
                          return Card(
                            child: ListTile(
                              title: Text('${s.tr('Round', 'ዙር')} ${inst.roundNumber} • ${Formatters.money(inst.totalAmount)}'),
                              subtitle: Text('${s.tr('Due', 'የመክፈያ ቀን')}: ${inst.dueDate}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StatusBadge(inst.status),
                                  if (inst.canSubmit) ...[
                                    const SizedBox(width: 8),
                                    FilledButton(
                                      onPressed: () => _submitPaymentDialog(context, ref, inst),
                                      child: Text(s.tr('Pay', 'ክፈል')),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      submissions.isEmpty
                          ? Center(child: Text(s.tr('No payment submissions yet.', 'እስካሁን ምንም የክፍያ ማረጋገጫ አልተላከም።')))
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: submissions.length,
                              itemBuilder: (_, i) {
                                final sub = submissions[i];
                                return Card(
                                  child: ListTile(
                                    title: Text('${s.tr('Round', 'ዙር')} ${sub.instalment?.roundNumber ?? '-'} • ${Formatters.money(sub.submittedAmount)}'),
                                    subtitle: Text(
                                      '${sub.paymentMethod}${sub.transactionRef != null ? ' • ${s.tr('Ref', 'መለያ')}: ${sub.transactionRef}' : ''}${sub.rejectionReason != null ? '\n${s.tr('Rejected', 'ውድቅ የተደረገ')}: ${sub.rejectionReason}' : ''}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (sub.hasReceipt)
                                          IconButton(
                                            icon: const Icon(Icons.receipt_long_outlined),
                                            tooltip: s.tr('View Receipt', 'ደረሰኝ ይመልከቱ'),
                                            onPressed: () => ZoomableImageDialog.show(
                                              context,
                                              title: s.tr('My Receipt', 'የእኔ ደረሰኝ'),
                                              apiPath: '/member/payments/${sub.id}/receipt',
                                            ),
                                          ),
                                        StatusBadge(sub.status),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                      groupWinners.isEmpty
                          ? Center(child: Text(s.tr('No winners recorded yet.', 'እስካሁን ምንም አሸናፊዎች አልተመዘገቡም።')))
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: groupWinners.length,
                              itemBuilder: (_, i) {
                                final w = groupWinners[i];
                                return Card(
                                  child: ListTile(
                                    title: Text('${s.tr('Round', 'ዙር')} ${w.roundNumber}: ${w.winner?.fullName ?? '${s.tr('User', 'ተጠቃሚ')} #${w.winnerUserId}'}'),
                                    subtitle: Text('${s.tr('Method', 'ዘዴ')}: ${w.drawMethod} • ${Formatters.date(w.drawnAt)}'),
                                  ),
                                );
                              },
                            ),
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

  Future<void> _submitPaymentDialog(BuildContext context, WidgetRef ref, Instalment inst) async {
    final s = ref.read(stringsProvider);
    final amountCtrl = TextEditingController(text: inst.totalAmount);
    final refCtrl = TextEditingController();
    String method = 'TELEBIRR';
    File? receipt;
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('${s.tr('Submit Payment (Round', 'ክፍያ አስገባ (ዙር')} ${inst.roundNumber})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogErrorBanner(dialogError),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: s.tr('Amount Paid (ETB)', 'የተከፈለ መጠን (ብር)')),
                ),
                const SizedBox(height: 10),
                AppDropdownField<String>(
                  label: s.tr('Payment Method', 'የክፍያ ዘዴ'),
                  value: method,
                  options: [
                    const AppDropdownOption(value: 'TELEBIRR', label: 'Telebirr'),
                    AppDropdownOption(value: 'CBE', label: s.tr('CBE / Bank Transfer', 'CBE / የባንክ ዝውውር')),
                    const AppDropdownOption(value: 'MPESA', label: 'M-Pesa'),
                    AppDropdownOption(value: 'OTHER', label: s.tr('Other', 'ሌላ')),
                  ],
                  onChanged: (v) => setState(() => method = v),
                ),
                const SizedBox(height: 10),
                TextField(controller: refCtrl, decoration: InputDecoration(labelText: s.tr('Transaction Ref (optional)', 'የግብይት መለያ (አማራጭ)'))),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await ImageHelper.pickAndCompress();
                    if (f != null) setState(() => receipt = f);
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(receipt == null ? s.tr('Attach Receipt (required)', 'ደረሰኝ አያይዝ (ግዴታ)') : s.tr('Receipt Compressed & Ready', 'ደረሰኝ ተዘጋጅቷል')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            LoadingFilledButton(
              isLoading: saving,
              label: saving ? s.tr('Submitting...', 'በመላክ ላይ...') : s.tr('Submit Proof', 'ማረጋገጫ ላክ'),
              onPressed: () async {
                if (receipt == null) {
                  setState(() => dialogError = s.tr('Please attach a payment receipt screenshot.', 'እባክዎ የክፍያ ደረሰኝ ፎቶ ያያይዙ።'));
                  return;
                }
                setState(() {
                  dialogError = null;
                  saving = true;
                });
                try {
                  await ref.read(ekubRepositoryProvider).submitPayment(
                        instalmentId: inst.id,
                        amount: amountCtrl.text.trim(),
                        paymentMethod: method,
                        transactionRef: refCtrl.text.trim(),
                        receiptFile: receipt,
                      );
                  ref.invalidate(memberEkubDetailProvider(ekubId));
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
