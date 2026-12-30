import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/user.dart';
import '../../../shared/repositories/ekub_repository.dart';

final memberSearchQueryProvider = StateProvider.autoDispose<String>((ref) => '');

final collectorMembersProvider = FutureProvider.autoDispose<List<AppUser>>((ref) {
  final search = ref.watch(memberSearchQueryProvider);
  return ref.watch(ekubRepositoryProvider).searchMembers(search: search);
});

class CollectorMembersScreen extends ConsumerWidget {
  const CollectorMembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(collectorMembersProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.memberRegistry),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showMemberForm(context, ref),
        icon: const Icon(Icons.person_add),
        label: Text(s.registerMember),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: s.searchMembersHint,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (v) => ref.read(memberSearchQueryProvider.notifier).state = v,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(collectorMembersProvider),
              child: AsyncValueWidget<List<AppUser>>(
                value: members,
                onRetry: () => ref.invalidate(collectorMembersProvider),
                data: (list) {
                  if (list.isEmpty) {
                    return Center(child: Text(s.tr('No members found.', 'ምንም አባላት አልተገኙም።')));
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final m = list[i];
                      return Card(
                        child: ListTile(
                          title: Text(m.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${m.phoneNumber}${m.address != null ? ' • ${m.address}' : ''}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusBadge(m.isActive ? 'ACTIVE' : 'INACTIVE'),
                              IconButton(
                                icon: Icon(
                                  m.isActive ? Icons.pause_circle_outline : Icons.play_circle_outline,
                                  color: m.isActive ? Colors.orange : Colors.green,
                                ),
                                tooltip: m.isActive ? s.tr('Deactivate', 'አግድ') : s.tr('Activate', 'አንቃ'),
                                onPressed: () => _toggleMemberActive(context, ref, m),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _showMemberForm(context, ref, existing: m),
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
          ),
        ],
      ),
    );
  }

  Future<void> _toggleMemberActive(BuildContext context, WidgetRef ref, AppUser member) async {
    final s = ref.read(stringsProvider);
    final nextActive = !member.isActive;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(nextActive
            ? s.tr('Activate Member?', 'አባሉን ያንቁ?')
            : s.tr('Deactivate Member?', 'አባሉን ያግዱ?')),
        content: Text(nextActive
            ? s.tr('${member.fullName} will be able to sign in again.', '${member.fullName} እንደገና መግባት ይችላሉ።')
            : s.tr('${member.fullName} will be signed out and blocked from signing in.', '${member.fullName} ከመተግበሪያው ይወጣሉ እና መግባት አይችሉም።')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.tr('Cancel', 'ይቅር'))),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(nextActive ? s.tr('Activate', 'አንቃ') : s.tr('Deactivate', 'አግድ')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(ekubRepositoryProvider).updateMember(member.id, {'is_active': nextActive});
      ref.invalidate(collectorMembersProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _showMemberForm(BuildContext context, WidgetRef ref, {AppUser? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phoneNumber ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final gNameCtrl = TextEditingController(text: existing?.guarantorName ?? '');
    final gPhoneCtrl = TextEditingController(text: existing?.guarantorPhone ?? '');
    final pinCtrl = TextEditingController();
    bool useDefaultPin = existing == null;
    bool isActive = existing?.isActive ?? true;
    String? dialogError;
    bool saving = false;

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
                Text(
                  existing == null ? s.tr('Register New Member', 'አዲስ አባል መዝግብ') : s.tr('Edit Member', 'አባል አርትዕ'),
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                DialogErrorBanner(dialogError),
                TextField(
                  controller: nameCtrl,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: s.tr('Full Name', 'ሙሉ ስም'), counterText: ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 13,
                  decoration: InputDecoration(
                    labelText: s.tr('Phone Number', 'ስልክ ቁጥር'),
                    hintText: '09xxxxxxxx',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  maxLength: 120,
                  decoration: InputDecoration(labelText: s.tr('Address (optional)', 'አድራሻ (አማራጭ)'), counterText: ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gNameCtrl,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: s.tr('Guarantor Name (optional)', 'የዋስ ስም (አማራጭ)'), counterText: ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 13,
                  decoration: InputDecoration(
                    labelText: s.tr('Guarantor Phone (optional)', 'የዋስ ስልክ (አማራጭ)'),
                    hintText: '09xxxxxxxx',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.tr('Use automatic default PIN (0000)', 'ነባሪ ፒን (0000) ተጠቀም')),
                  value: useDefaultPin,
                  onChanged: (v) => setState(() => useDefaultPin = v),
                ),
                if (!useDefaultPin)
                  TextField(
                    controller: pinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: InputDecoration(
                      labelText: existing == null ? s.tr('Custom PIN (4–6 digits)', 'ብጁ ፒን (4–6 አሃዝ)') : s.tr('New PIN (leave blank to keep)', 'አዲስ ፒን (ባዶ ይተዉት)'),
                      counterText: '',
                    ),
                  ),
                if (existing != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.tr('Account Active', 'መለያ ንቁ ነው')),
                    value: isActive,
                    onChanged: (v) => setState(() => isActive = v),
                  ),
                const SizedBox(height: 14),
                LoadingFilledButton(
                  isLoading: saving,
                  label: saving
                      ? s.tr('Saving...', 'በማስቀመጥ ላይ...')
                      : (existing == null ? s.tr('Register Member', 'አባል መዝግብ') : s.tr('Save Changes', 'ለውጦችን አስቀምጥ')),
                  onPressed: () async {
                    setState(() {
                      dialogError = null;
                      saving = true;
                    });
                    try {
                      final repo = ref.read(ekubRepositoryProvider);
                      final payload = <String, dynamic>{
                        'full_name': nameCtrl.text.trim(),
                        'phone_number': phoneCtrl.text.trim(),
                        'address': addrCtrl.text.trim().isEmpty ? null : addrCtrl.text.trim(),
                        'guarantor_name': gNameCtrl.text.trim().isEmpty ? null : gNameCtrl.text.trim(),
                        'guarantor_phone': gPhoneCtrl.text.trim().isEmpty ? null : gPhoneCtrl.text.trim(),
                      };
                      if (existing == null) {
                        payload['use_default_pin'] = useDefaultPin;
                        if (!useDefaultPin) payload['pin'] = pinCtrl.text.trim();
                        await repo.createMember(payload);
                      } else {
                        payload['is_active'] = isActive;
                        if (useDefaultPin) {
                          payload['use_default_pin'] = true;
                        } else if (pinCtrl.text.trim().isNotEmpty) {
                          payload['pin'] = pinCtrl.text.trim();
                        }
                        await repo.updateMember(existing.id, payload);
                      }
                      ref.invalidate(collectorMembersProvider);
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
}
