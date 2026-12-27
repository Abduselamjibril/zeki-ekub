import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/instalment.dart';
import '../../../shared/repositories/ekub_repository.dart';

final collectorOverdueProvider = FutureProvider.autoDispose<List<Instalment>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchOverdueInstalments();
});

class CollectorOverdueScreen extends ConsumerWidget {
  const CollectorOverdueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overdue = ref.watch(collectorOverdueProvider);
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.overdueInstalments),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(collectorOverdueProvider),
        child: AsyncValueWidget<List<Instalment>>(
          value: overdue,
          onRetry: () => ref.invalidate(collectorOverdueProvider),
          data: (list) {
            if (list.isEmpty) {
              return Center(child: Text(s.tr('No overdue instalments.', 'ምንም ያለፈባቸው ክፍያዎች የሉም።')));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final item = list[i];
                return Card(
                  child: ListTile(
                    title: Text('${item.user?.fullName ?? s.tr('Member', 'አባል')} • ${item.ekub?.name ?? s.tr('Ekub', 'እቁብ')}'),
                    subtitle: Text('${s.tr('Round', 'ዙር')} ${item.roundNumber} • ${s.tr('Due', 'የመክፈያ ቀን')} ${item.dueDate} • ${Formatters.money(item.totalAmount)}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(item.status),
                        IconButton(
                          icon: const Icon(Icons.notifications_active_outlined),
                          tooltip: s.tr('Send Reminder', 'ማስታወሻ ላክ'),
                          onPressed: () async {
                            await ref.read(ekubRepositoryProvider).sendOverdueReminders(item.ekubId);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.tr('Overdue reminders sent.', 'ያለፈበት ክፍያ ማስታወሻዎች ተልከዋል።'))),
                              );
                            }
                          },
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
}
