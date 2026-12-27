import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/formatters.dart';
import '../../../shared/models/app_notification.dart';
import '../../../shared/repositories/ekub_repository.dart';

final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchNotifications();
});

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.notifications),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(notificationsProvider),
        child: AsyncValueWidget<List<AppNotification>>(
          value: notifications,
          onRetry: () => ref.invalidate(notificationsProvider),
          data: (list) {
            if (list.isEmpty) {
              return Center(child: Text(s.noNotifications));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final n = list[i];
                return Card(
                  color: n.isRead ? Colors.white : const Color(0xFFEEF7F3),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: n.isRead
                          ? Colors.grey.shade200
                          : const Color(0xFF0F6B4E).withValues(alpha: 0.14),
                      child: Icon(
                        n.isRead ? Icons.notifications_none : Icons.notifications_active,
                        color: n.isRead ? Colors.grey.shade600 : const Color(0xFF0F6B4E),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.bold),
                          ),
                        ),
                        if (!n.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF0F6B4E),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${n.body}\n${Formatters.dateTime(n.createdAt)}'),
                    ),
                    isThreeLine: true,
                    onTap: n.isRead
                        ? null
                        : () async {
                            await ref.read(ekubRepositoryProvider).markNotificationRead(n.id);
                            ref.invalidate(notificationsProvider);
                          },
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
