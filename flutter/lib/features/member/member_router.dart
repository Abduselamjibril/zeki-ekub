import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/auth/auth_provider.dart';
import '../../shared/auth/change_pin_screen.dart';
import '../../shared/auth/login_screen.dart';
import 'claims/member_claims_screen.dart';
import 'credit/member_credit_screen.dart';
import 'dashboard/member_home_screen.dart';
import 'ekubs/member_ekub_detail_screen.dart';
import 'notifications/notifications_screen.dart';
import 'payouts/member_payouts_screen.dart';

final memberRouterProvider = Provider<GoRouter>((ref) {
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
      GoRoute(path: '/', builder: (_, _) => const MemberHomeScreen()),
      GoRoute(path: '/change-pin', builder: (_, _) => const ChangePinScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(
        path: '/ekubs/:id',
        builder: (_, state) => MemberEkubDetailScreen(
          ekubId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(path: '/claims', builder: (_, _) => const MemberClaimsScreen()),
      GoRoute(path: '/credit', builder: (_, _) => const MemberCreditScreen()),
      GoRoute(path: '/payouts', builder: (_, _) => const MemberPayoutsScreen()),
    ],
  );
});
