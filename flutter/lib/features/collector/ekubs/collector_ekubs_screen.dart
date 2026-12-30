import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/models/user.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../dashboard/collector_dashboard_screen.dart';

final collectorEkubsProvider = FutureProvider.autoDispose<List<Ekub>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchCollectorEkubs();
});

class CollectorEkubsScreen extends ConsumerWidget {
  const CollectorEkubsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ekubs = ref.watch(collectorEkubsProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.ekubsTitle),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateEkubDialog(context, ref),
        icon: const Icon(Icons.add),
        label: Text(s.newEkub),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(collectorEkubsProvider),
        child: AsyncValueWidget<List<Ekub>>(
          value: ekubs,
          onRetry: () => ref.invalidate(collectorEkubsProvider),
          data: (list) {
            if (list.isEmpty) {
              return Center(child: Text(s.tr('No Ekubs created yet. Tap "New Ekub" to start.', 'እስካሁን ምንም እቁብ አልተፈጠረም። ለመጀመር "አዲስ እቁብ" የሚለውን ይንኩ።')));
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final e = list[i];
                return Card(
                  child: ListTile(
                    title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      s.tr(
                        '${e.isGroup ? 'Group Rotating' : 'Individual Credit'} • ${Formatters.money(e.baseAmount)} • ${e.frequency} (${e.totalRounds} rounds)',
                        '${e.isGroup ? 'የቡድን ተዘዋዋሪ' : 'የግል ቁጠባና ብድር'} • ${Formatters.money(e.baseAmount)} • ${e.frequency} (${e.totalRounds} ዙሮች)',
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        StatusBadge(e.maturityPayoutStatus == 'NOT_PAID' ? 'COMPLETED — PAYOUT UNPAID' : e.status),
                        const SizedBox(height: 4),
                        Text(s.tr('${e.membersCount ?? 0} members', '${e.membersCount ?? 0} አባላት'), style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                    onTap: () => context.push('/ekubs/${e.id}'),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showCreateEkubDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final commValCtrl = TextEditingController(text: '0');
    final roundsCtrl = TextEditingController(text: '10');
    final customDaysCtrl = TextEditingController();
    final leadMinCtrl = TextEditingController(text: '1440');
    final startCtrl = TextEditingController(text: DateTime.now().toIso8601String().split('T').first);

    String type = 'GROUP_ROTATING';
    String commType = 'PERCENTAGE';
    String frequency = 'MONTHLY';
    bool autoDraw = false; // Off by default per plan
    String? dialogError;
    bool saving = false;
    int? selectedMemberId;
    String? selectedMemberLabel;
    List<AppUser> allMembers = [];
    try {
      allMembers = await ref.read(ekubRepositoryProvider).searchMembers();
    } catch (_) {}

    if (!context.mounted) return;
    final s = ref.read(stringsProvider);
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
                Text(s.tr('Create Ekub (Draft)', 'እቁብ ፍጠር (ረቂቅ)'), style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                DialogErrorBanner(dialogError),
                TextField(controller: nameCtrl, decoration: InputDecoration(labelText: s.tr('Ekub Name', 'የእቁብ ስም'))),
                const SizedBox(height: 10),
                AppDropdownField<String>(
                  label: s.tr('Ekub Type', 'የእቁብ ዓይነት'),
                  value: type,
                  options: [
                    AppDropdownOption(value: 'GROUP_ROTATING', label: s.tr('Group Rotating Ekub', 'የቡድን ተዘዋዋሪ እቁብ')),
                    AppDropdownOption(value: 'INDIVIDUAL_DAILY_CREDIT', label: s.tr('Individual Savings & Credit', 'የግል ቁጠባና ብድር')),
                  ],
                  onChanged: (v) => setState(() {
                    type = v;
                    if (v != 'INDIVIDUAL_DAILY_CREDIT') {
                      selectedMemberId = null;
                      selectedMemberLabel = null;
                    }
                  }),
                ),
                if (type == 'INDIVIDUAL_DAILY_CREDIT') ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await _pickSingleMember(ctx, allMembers, selectedMemberId, s);
                      if (picked != null) {
                        setState(() {
                          selectedMemberId = picked.id;
                          selectedMemberLabel = '${picked.fullName} (${picked.phoneNumber})';
                        });
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: s.tr('Select Member (Individual Ekub)', 'አባል ይምረጡ (የግል እቁብ)'),
                        suffixIcon: const Icon(Icons.search),
                      ),
                      isEmpty: selectedMemberLabel == null,
                      child: Text(
                        selectedMemberLabel ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: s.tr('Base Contribution Amount (ETB)', 'መደበኛ የክፍያ መጠን (ብር)')),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AppDropdownField<String>(
                        label: s.tr('Commission Type', 'የኮሚሽን ዓይነት'),
                        value: commType,
                        options: [
                          AppDropdownOption(value: 'PERCENTAGE', label: s.tr('Percentage (%)', 'በመቶኛ (%)')),
                          AppDropdownOption(value: 'FIXED', label: s.tr('Fixed (ETB)', 'ቋሚ (ብር)')),
                        ],
                        onChanged: (v) => setState(() => commType = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: commValCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: s.tr('Commission Value', 'የኮሚሽን መጠን')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AppDropdownField<String>(
                  label: s.tr('Frequency', 'ድግግሞሽ'),
                  value: frequency,
                  options: [
                    AppDropdownOption(value: 'DAILY', label: s.tr('Daily', 'በየቀኑ')),
                    AppDropdownOption(value: 'EVERY_3_DAYS', label: s.tr('Every 3 Days', 'በየ3 ቀኑ')),
                    AppDropdownOption(value: 'WEEKLY', label: s.tr('Weekly', 'ሳምንታዊ')),
                    AppDropdownOption(value: 'MONTHLY', label: s.tr('Monthly', 'ወርሃዊ')),
                    AppDropdownOption(value: 'CUSTOM', label: s.tr('Custom Days', 'ብጁ ቀናት')),
                  ],
                  onChanged: (v) => setState(() => frequency = v),
                ),
                if (frequency == 'CUSTOM') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: customDaysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: s.tr('Custom Interval (days)', 'ብጁ ክፍተት (ቀናት)')),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: roundsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.tr('Total Rounds', 'ጠቅላላ ዙሮች')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: startCtrl,
                        decoration: InputDecoration(labelText: s.tr('Start Date (YYYY-MM-DD)', 'የመጀመሪያ ቀን (YYYY-MM-DD)')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: leadMinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: s.tr('Draw Reminder Lead (minutes)', 'የዕጣ ማስታወሻ ቀድሞ (ደቂቃ)')),
                ),
                if (type == 'GROUP_ROTATING')
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.tr('Enable automatic draw (requires per-round approval)', 'ራስ-ሰር ዕጣ አንቃ (ለእያንዳንዱ ዙር ፈቃድ ይጠይቃል)')),
                    value: autoDraw,
                    onChanged: (v) => setState(() => autoDraw = v),
                  ),
                const SizedBox(height: 14),
                LoadingFilledButton(
                  isLoading: saving,
                  label: saving ? s.tr('Saving...', 'በማስቀመጥ ላይ...') : s.tr('Save Draft Ekub', 'ረቂቅ እቁብ አስቀምጥ'),
                  onPressed: () async {
                    if (type == 'INDIVIDUAL_DAILY_CREDIT' && selectedMemberId == null) {
                      setState(() => dialogError = s.tr('Please select a member for this Individual Ekub.', 'ለዚህ የግል እቁብ እባክዎ አባል ይምረጡ።'));
                      return;
                    }
                    setState(() {
                      dialogError = null;
                      saving = true;
                    });
                    try {
                      final repo = ref.read(ekubRepositoryProvider);
                      final created = await repo.createEkub({
                        'name': nameCtrl.text.trim(),
                        'type': type,
                        'base_amount': double.tryParse(amountCtrl.text.trim()) ?? 0,
                        'commission_type': commType,
                        'commission_value': double.tryParse(commValCtrl.text.trim()) ?? 0,
                        'frequency': frequency,
                        if (frequency == 'CUSTOM') 'custom_interval_days': int.tryParse(customDaysCtrl.text.trim()),
                        'total_rounds': int.tryParse(roundsCtrl.text.trim()) ?? 1,
                        'start_date': startCtrl.text.trim(),
                        'automatic_draw_enabled': autoDraw,
                        'draw_reminder_lead_minutes': int.tryParse(leadMinCtrl.text.trim()) ?? 1440,
                      });
                      if (type == 'INDIVIDUAL_DAILY_CREDIT' && selectedMemberId != null) {
                        await repo.assignMembers(created.id, [selectedMemberId!]);
                      }
                      ref.invalidate(collectorEkubsProvider);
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
        ),
      ),
    );
  }

  Future<AppUser?> _pickSingleMember(BuildContext context, List<AppUser> members, int? currentId, AppStrings s) async {
    String query = '';
    return showDialog<AppUser>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? members
              : members.where((u) =>
                  u.fullName.toLowerCase().contains(q) ||
                  u.phoneNumber.toLowerCase().contains(q)).toList();
          return AlertDialog(
            title: Text(s.tr('Select Member', 'አባል ይምረጡ')),
            content: SizedBox(
              width: 360,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: s.tr('Search by name or phone...', 'በስም ወይም በስልክ ይፈልጉ...'),
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(child: Text(s.tr('No matching members.', 'ተዛማጅ አባላት የሉም።')))
                        : ListView(
                            children: filtered.map((u) {
                              final selected = u.id == currentId;
                              return ListTile(
                                title: Text(u.fullName),
                                subtitle: Text(u.phoneNumber),
                                trailing: selected ? const Icon(Icons.check_circle, color: Colors.green) : null,
                                onTap: () => Navigator.pop(ctx, u),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.tr('Cancel', 'ይቅር'))),
            ],
          );
        },
      ),
    );
  }
}
