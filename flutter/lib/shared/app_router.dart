import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/collector/claims/collector_claims_screen.dart';
import '../features/collector/credit/collector_credit_screen.dart';
import '../features/collector/dashboard/collector_dashboard_screen.dart';
import '../features/collector/draws/collector_draw_round_screen.dart';
import '../features/collector/ekubs/collector_ekub_detail_screen.dart';
import '../features/collector/ekubs/collector_ekubs_screen.dart';
import '../features/collector/members/collector_members_screen.dart';
import '../features/collector/payouts/collector_payouts_screen.dart';
import '../features/collector/reports/collector_overdue_screen.dart';
import '../features/member/claims/member_claims_screen.dart';
import '../features/member/credit/member_credit_screen.dart';
import '../features/member/dashboard/member_home_screen.dart';
import '../features/member/ekubs/member_ekub_detail_screen.dart';
import '../features/member/notifications/notifications_screen.dart';
import '../features/member/payouts/member_payouts_screen.dart';
import 'auth/auth_provider.dart';
import 'auth/change_pin_screen.dart';
import 'auth/login_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (_, state) {
      final auth = ref.read(authProvider);
      final loggingIn = state.matchedLocation == '/login';
      if (!auth.isAuthenticated) return loggingIn ? null : '/login';
      if (loggingIn) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorDashboardScreen()
            : const MemberHomeScreen(),
      ),
      GoRoute(path: '/change-pin', builder: (_, _) => const ChangePinScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(
        path: '/members',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorMembersScreen()
            : const MemberHomeScreen(),
      ),
      GoRoute(
        path: '/ekubs',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorEkubsScreen()
            : const MemberHomeScreen(),
      ),
      GoRoute(
        path: '/ekubs/:id',
        builder: (_, state) {
          final id = int.parse(state.pathParameters['id']!);
          return ref.read(authProvider).isCollector
              ? CollectorEkubDetailScreen(ekubId: id)
              : MemberEkubDetailScreen(ekubId: id);
        },
      ),
      GoRoute(
        path: '/ekubs/:id/draws/:round',
        builder: (_, state) {
          if (!ref.read(authProvider).isCollector) return const MemberHomeScreen();
          return CollectorDrawRoundScreen(
            ekubId: int.parse(state.pathParameters['id']!),
            round: int.parse(state.pathParameters['round']!),
          );
        },
      ),
      GoRoute(
        path: '/claims',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorClaimsScreen()
            : const MemberClaimsScreen(),
      ),
      GoRoute(
        path: '/credit',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorCreditScreen()
            : const MemberCreditScreen(),
      ),
      GoRoute(
        path: '/payouts',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorPayoutsScreen()
            : const MemberPayoutsScreen(),
      ),
      GoRoute(
        path: '/overdue',
        builder: (_, _) => ref.read(authProvider).isCollector
            ? const CollectorOverdueScreen()
            : const MemberHomeScreen(),
      ),
    ],
  );
});
