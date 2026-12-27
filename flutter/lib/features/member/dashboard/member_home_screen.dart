import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/action_ticker_banner.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/notification_bell_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/zeki_logo.dart';
import '../../../shared/auth/auth_provider.dart';
import '../../../shared/models/ekub.dart';
import '../../../shared/models/instalment.dart';
import '../../../shared/models/payout.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../notifications/notifications_screen.dart';

final memberDashboardProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchMemberDashboard();
});

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(memberDashboardProvider);
    final user = ref.watch(authProvider).user;
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            const ZekiLogo(size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.appName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(
                    user != null ? '${user.fullName} • ${s.memberSubtitle}' : s.memberSubtitle,
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Center(child: ThemeToggleButton(onAppBar: true)),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 2),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
          const NotificationBellButton(),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'pin') context.push('/change-pin');
              if (v == 'logout') ref.read(authProvider.notifier).logout();
            },
            itemBuilder: (ctx) {
              final iconColor = Theme.of(ctx).colorScheme.onSurface;
              return [
                PopupMenuItem(
                  value: 'pin',
                  child: Row(children: [Icon(Icons.lock_reset, size: 18, color: iconColor), const SizedBox(width: 8), Text(s.changePin)]),
                ),
                PopupMenuItem(
                  value: 'logout',
                  child: Row(children: [Icon(Icons.logout, size: 18, color: iconColor), const SizedBox(width: 8), Text(s.logout)]),
                ),
              ];
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(memberDashboardProvider);
          ref.invalidate(notificationsProvider);
        },
        child: AsyncValueWidget<List<Map<String, dynamic>>>(
          value: dash,
          onRetry: () => ref.invalidate(memberDashboardProvider),
          data: (items) {
            final alerts = _buildAlerts(items, s);
            return ListView(
              padding: const EdgeInsets.all(14),
              children: [
                ActionTickerBanner(items: alerts),
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.how_to_vote_outlined,
                        label: s.claimProposals,
                        onTap: () => context.push('/claims'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.request_quote_outlined,
                        label: s.creditRequests,
                        onTap: () => context.push('/credit'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.payments_outlined,
                        label: s.myPayouts,
                        onTap: () => context.push('/payouts'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  s.myEkubs,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(child: Text(s.noEkubsEnrolled)),
                  ),
                ...items.map((item) {
                  final ekub = Ekub.fromJson(item['ekub'] as Map<String, dynamic>);
                  final instalments = (item['instalments'] as List? ?? [])
                      .map((e) => Instalment.fromJson(e as Map<String, dynamic>))
                      .toList();
                  final paidCount = instalments.where((i) => i.status == 'PAID').length;
                  final nextDueJson = item['next_due'] as Map<String, dynamic>?;
                  final nextDue = nextDueJson != null ? Instalment.fromJson(nextDueJson) : null;
                  final claimState = item['claim_state']?.toString() ?? 'NOT_CLAIMED';

                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.push('/ekubs/${ekub.id}'),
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
                                  ekub.maturityPayoutStatus == 'NOT_PAID'
                                      ? 'COMPLETED — PAYOUT UNPAID'
                                      : ekub.status,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${Formatters.money(ekub.baseAmount)} + ${ekub.commissionValue}${ekub.commissionType == 'PERCENTAGE' ? '%' : ' ${s.tr('ETB', 'ብር')}'} ${s.tr('comm.', 'ኮሚሽን')}',
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                minHeight: 7,
                                value: instalments.isEmpty ? 0 : paidCount / instalments.length,
                                backgroundColor: Colors.grey.shade200,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${s.paid} $paidCount / ${instalments.length} ${s.rounds}', style: const TextStyle(fontSize: 12)),
                                if (ekub.isGroup) Text('${s.tr('Claim', 'ይገባኛል')}: $claimState', style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                            if (nextDue != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                '${s.nextDue}: ${s.tr('Round', 'ዙር')} ${nextDue.roundNumber} (${nextDue.dueDate}) • ${Formatters.money(nextDue.totalAmount)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: nextDue.status == 'OVERDUE' ? Colors.red.shade700 : AppTheme.primaryEmerald,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }

  List<ActionTickerItem> _buildAlerts(List<Map<String, dynamic>> items, AppStrings s) {
    final alerts = <ActionTickerItem>[];
    for (final item in items) {
      final ekub = Ekub.fromJson(item['ekub'] as Map<String, dynamic>);
      final instalments = (item['instalments'] as List? ?? [])
          .map((e) => Instalment.fromJson(e as Map<String, dynamic>))
          .toList();
      final payouts = (item['payouts'] as List? ?? [])
          .map((e) => Payout.fromJson(e as Map<String, dynamic>))
          .toList();
      final openProposals = item['open_claim_proposals'] as List? ?? [];
      final creditRequests = item['credit_requests'] as List? ?? [];

      for (final p in payouts) {
        if (p.status == 'DISPUTED') {
          alerts.add(ActionTickerItem(
            title: s.tr('Payout Disputed — ${ekub.name}', 'የክፍያ አለመግባባት — ${ekub.name}'),
            subtitle: s.tr(
              '${Formatters.money(p.amount)} dispute under review — tap for details',
              '${Formatters.money(p.amount)} አለመግባባት በመታየት ላይ — ዝርዝር ለማየት ይንኩ',
            ),
            route: '/payouts',
            isUrgent: true,
          ));
        } else if (p.canConfirm) {
          alerts.add(ActionTickerItem(
            title: p.status == 'RESOLUTION_RECORDED'
                ? s.tr('Payout Resolution Recorded', 'የክፍያ መፍትሄ ተመዝግቧል')
                : s.tr('Payout Awaiting Your Confirmation', 'ክፍያ ማረጋገጫዎን ይጠብቃል'),
            subtitle: s.tr(
              '${ekub.name}: ${Formatters.money(p.amount)} — tap to inspect slip & confirm',
              '${ekub.name}: ${Formatters.money(p.amount)} — ደረሰኝ አይተው ያረጋግጡ',
            ),
            route: '/payouts',
          ));
        }
      }

      if (openProposals.isNotEmpty) {
        alerts.add(ActionTickerItem(
          title: s.tr('Group Claim Proposal (${openProposals.length})', 'የቡድን እጣ ሀሳብ (${openProposals.length})'),
          subtitle: s.tr(
            '${ekub.name}: tap to view and register your response',
            '${ekub.name}: ለማየት እና ምላሽ ለመስጠት ይንኩ',
          ),
          route: '/claims',
        ));
      }

      final pendingConsent = creditRequests.any(
        (c) => c is Map && c['status'] == 'PENDING_MEMBER_APPROVAL',
      );
      if (pendingConsent) {
        alerts.add(ActionTickerItem(
          title: s.tr('Credit Request Needs Your Consent', 'የብድር ጥያቄ ፈቃድዎን ይፈልጋል'),
          subtitle: s.tr(
            '${ekub.name}: tap to confirm your in-person credit request',
            '${ekub.name}: የብድር ጥያቄዎን ለማረጋገጥ ይንኩ',
          ),
          route: '/credit',
        ));
      }

      final rejectedCount = instalments.where((i) => i.status == 'REJECTED').length;
      if (rejectedCount > 0) {
        alerts.add(ActionTickerItem(
          title: s.tr('Payment Rejected — ${ekub.name}', 'ክፍያ ውድቅ ተደርጓል — ${ekub.name}'),
          subtitle: s.tr(
            '$rejectedCount instalment(s) rejected — tap to see reason & resubmit',
            '$rejectedCount ክፍያ(ዎች) ውድቅ ተደርገዋል — ምክንያቱን ለማየት ይንኩ',
          ),
          route: '/ekubs/${ekub.id}',
          isUrgent: true,
        ));
      }

      final overdueCount = instalments.where((i) => i.status == 'OVERDUE').length;
      if (overdueCount > 0) {
        alerts.add(ActionTickerItem(
          title: s.tr('Overdue Instalment — ${ekub.name}', 'ያለፈበት ክፍያ — ${ekub.name}'),
          subtitle: s.tr(
            '$overdueCount overdue round(s) — tap to pay now',
            '$overdueCount ያለፈበት ዙር(ዎች) — አሁን ለመክፈል ይንኩ',
          ),
          route: '/ekubs/${ekub.id}',
          isUrgent: true,
        ));
      }
    }
    return alerts;
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: AppTheme.primaryEmerald, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
