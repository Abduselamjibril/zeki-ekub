import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/action_ticker_banner.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/notification_bell_button.dart';
import '../../../core/widgets/zeki_logo.dart';
import '../../../shared/auth/auth_provider.dart';
import '../../../shared/repositories/ekub_repository.dart';
import '../../member/notifications/notifications_screen.dart';

final collectorDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(ekubRepositoryProvider).fetchCollectorDashboard();
});

class CollectorDashboardScreen extends ConsumerWidget {
  const CollectorDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(collectorDashboardProvider);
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
                    user != null ? '${user.fullName} • ${s.collectorSubtitle}' : s.collectorSubtitle,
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
          ref.invalidate(collectorDashboardProvider);
          ref.invalidate(notificationsProvider);
        },
        child: AsyncValueWidget<Map<String, dynamic>>(
          value: dash,
          onRetry: () => ref.invalidate(collectorDashboardProvider),
          data: (d) {
            final alerts = _buildAlerts(d, s);
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ActionTickerBanner(items: alerts),
                _SummaryHeroCard(data: d, s: s),
                const SizedBox(height: 18),
                Text(
                  s.actionQueues,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 8),
                _NavTile(
                  icon: Icons.groups_rounded,
                  title: s.ekubsAndProofs,
                  subtitle: s.tr(
                    '${d['active_ekubs'] ?? 0} active • ${d['pending_payment_reviews'] ?? 0} proofs pending',
                    '${d['active_ekubs'] ?? 0} ንቁ • ${d['pending_payment_reviews'] ?? 0} ማረጋገጫ የሚጠብቁ',
                  ),
                  badgeCount: (d['pending_payment_reviews'] as num?)?.toInt() ?? 0,
                  onTap: () => context.push('/ekubs'),
                ),
                _NavTile(
                  icon: Icons.person_search_rounded,
                  title: s.memberRegistry,
                  subtitle: s.memberRegistrySub,
                  onTap: () => context.push('/members'),
                ),
                _NavTile(
                  icon: Icons.rule_folder_rounded,
                  title: s.specialClaims,
                  subtitle: s.tr(
                    '${d['pending_claim_requests'] ?? 0} pending decisions / draws',
                    '${d['pending_claim_requests'] ?? 0} ውሳኔ / እጣ የሚጠብቁ',
                  ),
                  badgeCount: (d['pending_claim_requests'] as num?)?.toInt() ?? 0,
                  onTap: () => context.push('/claims'),
                ),
                _NavTile(
                  icon: Icons.request_quote_rounded,
                  title: s.individualCredit,
                  subtitle: s.tr(
                    '${d['pending_credit_requests'] ?? 0} pending credit requests',
                    '${d['pending_credit_requests'] ?? 0} የብድር ጥያቄዎች በመጠባበቅ ላይ',
                  ),
                  badgeCount: (d['pending_credit_requests'] as num?)?.toInt() ?? 0,
                  onTap: () => context.push('/credit'),
                ),
                _NavTile(
                  icon: Icons.payments_rounded,
                  title: s.payoutsAndDisputes,
                  subtitle: s.tr(
                    '${d['payouts_awaiting_confirmation'] ?? 0} awaiting • ${d['disputed_payouts'] ?? 0} disputed',
                    '${d['payouts_awaiting_confirmation'] ?? 0} በመጠባበቅ ላይ • ${d['disputed_payouts'] ?? 0} አለመግባባት',
                  ),
                  badgeCount: (d['disputed_payouts'] as num?)?.toInt() ?? 0,
                  urgentBadge: true,
                  onTap: () => context.push('/payouts'),
                ),
                _NavTile(
                  icon: Icons.warning_amber_rounded,
                  title: s.overdueInstalments,
                  subtitle: s.tr(
                    '${d['overdue_instalments'] ?? 0} overdue across Ekubs',
                    '${d['overdue_instalments'] ?? 0} ያለፈባቸው ክፍያዎች',
                  ),
                  badgeCount: (d['overdue_instalments'] as num?)?.toInt() ?? 0,
                  urgentBadge: true,
                  onTap: () => context.push('/overdue'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<ActionTickerItem> _buildAlerts(Map<String, dynamic> d, AppStrings s) {
    final items = <ActionTickerItem>[];
    final disputed = (d['disputed_payouts'] as num?)?.toInt() ?? 0;
    final awaiting = (d['payouts_awaiting_confirmation'] as num?)?.toInt() ?? 0;
    final proofs = (d['pending_payment_reviews'] as num?)?.toInt() ?? 0;
    final claims = (d['pending_claim_requests'] as num?)?.toInt() ?? 0;
    final credits = (d['pending_credit_requests'] as num?)?.toInt() ?? 0;
    final overdue = (d['overdue_instalments'] as num?)?.toInt() ?? 0;

    if (disputed > 0) {
      items.add(ActionTickerItem(
        title: s.tr('Payout Dispute ($disputed)', 'የክፍያ አለመግባባት ($disputed)'),
        subtitle: s.tr(
          '$disputed payout(s) disputed by recipient — tap to resolve or correct',
          '$disputed ክፍያ(ዎች) ላይ አለመግባባት ቀርቧል — ለመፍታት ይንኩ',
        ),
        route: '/payouts',
        isUrgent: true,
      ));
    }
    if (proofs > 0) {
      items.add(ActionTickerItem(
        title: s.tr('Payment Proofs Pending ($proofs)', 'የክፍያ ማረጋገጫዎች ($proofs)'),
        subtitle: s.tr(
          '$proofs member receipt(s) waiting for your verification',
          '$proofs የአባላት ደረሰኝ ማረጋገጫዎን ይጠብቃል',
        ),
        route: '/ekubs',
      ));
    }
    if (claims > 0) {
      items.add(ActionTickerItem(
        title: s.tr('Claim Arrangements ($claims)', 'የእጣ ጥያቄዎች ($claims)'),
        subtitle: s.tr(
          '$claims special claim request(s) or disputed draw(s) need action',
          '$claims ልዩ የእጣ ጥያቄ(ዎች) ውሳኔዎን ይፈልጋሉ',
        ),
        route: '/claims',
      ));
    }
    if (credits > 0) {
      items.add(ActionTickerItem(
        title: s.tr('Credit Requests ($credits)', 'የብድር ጥያቄዎች ($credits)'),
        subtitle: s.tr(
          '$credits individual credit request(s) pending',
          '$credits የብድር ጥያቄ(ዎች) በመጠባበቅ ላይ ናቸው',
        ),
        route: '/credit',
      ));
    }
    if (awaiting > 0) {
      items.add(ActionTickerItem(
        title: s.tr('Awaiting Confirmation ($awaiting)', 'ማረጋገጫ የሚጠብቁ ($awaiting)'),
        subtitle: s.tr(
          '$awaiting recorded payout(s) awaiting recipient confirmation',
          '$awaiting የተመዘገበ ክፍያ የተቀባይ ማረጋገጫ ይጠብቃል',
        ),
        route: '/payouts',
      ));
    }
    if (overdue > 0) {
      items.add(ActionTickerItem(
        title: s.tr('Overdue Instalments ($overdue)', 'ያለፈባቸው ክፍያዎች ($overdue)'),
        subtitle: s.tr(
          '$overdue overdue payment(s) — tap to view and send reminders',
          '$overdue ያለፈበት ክፍያ(ዎች) — ለማየት እና ማሳሰቢያ ለመላክ ይንኩ',
        ),
        route: '/overdue',
        isUrgent: true,
      ));
    }
    return items;
  }
}

class _SummaryHeroCard extends StatelessWidget {
  const _SummaryHeroCard({required this.data, required this.s});

  final Map<String, dynamic> data;
  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primaryEmerald, AppTheme.deepEmerald],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryEmerald.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppTheme.brightGold, size: 20),
              const SizedBox(width: 8),
              Text(
                s.collectionOverview,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _HeroStat(s.collected, Formatters.money(data['collected_amount']), highlight: true)),
              Expanded(child: _HeroStat(s.expected, Formatters.money(data['expected_amount']))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _HeroStat(s.commissionEarned, Formatters.money(data['earned_commission']))),
              Expanded(child: _HeroStat(s.activeDone, '${data['active_ekubs'] ?? 0} / ${data['completed_ekubs'] ?? 0}')),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: highlight ? AppTheme.brightGold : Colors.white,
          ),
        ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeCount = 0,
    this.urgentBadge = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badgeCount;
  final bool urgentBadge;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Theme.of(context).colorScheme.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badgeCount > 0)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: urgentBadge ? const Color(0xFFFCE8E6) : const Color(0xFFFEF7E0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: urgentBadge ? const Color(0xFFC5221F) : const Color(0xFFB06000),
                  ),
                ),
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
