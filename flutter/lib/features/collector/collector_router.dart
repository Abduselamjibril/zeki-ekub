import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/auth/auth_provider.dart';
import '../../shared/auth/change_pin_screen.dart';
import '../../shared/auth/login_screen.dart';
import '../member/notifications/notifications_screen.dart';
import 'claims/collector_claims_screen.dart';
import 'credit/collector_credit_screen.dart';
import 'dashboard/collector_dashboard_screen.dart';
import 'draws/collector_draw_round_screen.dart';
import 'ekubs/collector_ekub_detail_screen.dart';
import 'ekubs/collector_ekubs_screen.dart';
import 'members/collector_members_screen.dart';
import 'payouts/collector_payouts_screen.dart';
import 'reports/collector_overdue_screen.dart';

final collectorRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (_, state) {
      final loggingIn = state.matchedLocation == '/login';
      if (!auth.isAuthenticated) return loggingIn ? null : '/login';
      if (loggingIn) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/', builder: (_, _) => const CollectorDashboardScreen()),
      GoRoute(path: '/change-pin', builder: (_, _) => const ChangePinScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/members', builder: (_, _) => const CollectorMembersScreen()),
      GoRoute(path: '/ekubs', builder: (_, _) => const CollectorEkubsScreen()),
      GoRoute(
        path: '/ekubs/:id',
        builder: (_, state) => CollectorEkubDetailScreen(
          ekubId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/ekubs/:id/draws/:round',
        builder: (_, state) => CollectorDrawRoundScreen(
          ekubId: int.parse(state.pathParameters['id']!),
          round: int.parse(state.pathParameters['round']!),
        ),
      ),
      GoRoute(path: '/claims', builder: (_, _) => const CollectorClaimsScreen()),
      GoRoute(path: '/credit', builder: (_, _) => const CollectorCreditScreen()),
      GoRoute(path: '/payouts', builder: (_, _) => const CollectorPayoutsScreen()),
      GoRoute(path: '/overdue', builder: (_, _) => const CollectorOverdueScreen()),
    ],
  );
});
