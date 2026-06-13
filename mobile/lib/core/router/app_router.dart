import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/models/user.dart';
import '../../features/admin/screens/admin_member_edit_screen.dart';
import '../../features/admin/screens/admin_logs_screen.dart';
import '../../features/admin/screens/admin_screen.dart';
import '../../features/admin/screens/reset_requests_screen.dart';
import '../../features/board/screens/board_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/admin/screens/stats_screen.dart';
import '../../features/admin/screens/suspended_members_screen.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/biometric_lock_controller.dart';
import '../../features/auth/screens/awaiting_screen.dart';
import '../../features/auth/screens/biometric_lock_screen.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/common/main_shell.dart';
import '../../features/directory/screens/directory_screen.dart';
import '../../features/directory/screens/member_detail_screen.dart';
import '../../features/contracts/screens/contract_create_screen.dart';
import '../../features/contracts/screens/contracts_screen.dart';
import '../../features/events/screens/event_create_screen.dart';
import '../../features/events/screens/events_screen.dart';
import '../../features/events/screens/event_detail_screen.dart';
import '../../features/employees/screens/employees_screen.dart';
import '../../features/chat/screens/chat_groups_screen.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/chat/screens/group_create_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/profile/screens/delete_account_screen.dart';
import '../../features/profile/screens/legal_screen.dart';
import '../../features/profile/screens/profile_edit_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/suggestions/screens/suggestion_create_screen.dart';
import '../../features/suggestions/screens/suggestions_screen.dart';
import '../../features/update/screens/update_required_screen.dart';
import '../../data/services/version_service.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createRouter(WidgetRef ref) {
  final notifier = _AuthNotifier(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (ctx, state) {
      final loc = state.matchedLocation;
      // Public legal pages
      if (loc.startsWith('/legal/')) return null;

      // Force-update gate: blocks everything except itself.
      // Must short-circuit here — falling through to the onboarding/auth
      // logic below would cause /update-required → /onboarding redirect loops.
      final versionResult = ref.read(versionCheckProvider);
      if (loc == '/update-required') {
        // Stay on the gate while forceUpdate is true (or version still unknown).
        if (versionResult?.forceUpdate != false) return null;
        return '/';
      }
      if (versionResult?.forceUpdate == true) {
        return '/update-required';
      }

      // Onboarding can be visited directly
      if (loc == '/onboarding') return null;

      final auth = ref.read(authControllerProvider);
      if (!auth.initialized) return '/splash';

      final loggedIn = auth.user != null;
      final approved = auth.user?.status == UserStatus.approved;
      final onboardingState = ref.read(onboardingSeenProvider);

      final isAuthRoute =
          loc == '/login' || loc == '/register' || loc == '/forgot-password';
      final isAwaiting = loc == '/awaiting';
      final isSplash = loc == '/splash';
      final isLock = loc == '/lock';

      // While onboarding state is still loading, keep splash
      if (onboardingState == null && !isSplash) return '/splash';

      // Show onboarding only when not logged in and explicitly not yet seen
      if (!loggedIn &&
          onboardingState == false &&
          loc != '/onboarding' &&
          !isSplash) {
        return '/onboarding';
      }

      // Biometric lock — only when logged in. State must be resolved (not null).
      final lockState = ref.read(biometricLockProvider);
      if (loggedIn && approved && lockState == null && !isSplash) {
        return '/splash';
      }
      if (loggedIn && approved && lockState == true && !isLock) {
        return '/lock';
      }
      if (isLock && (!loggedIn || lockState != true)) {
        return loggedIn ? '/' : '/login';
      }

      // EDITORs only have access to events/contracts/profile.
      // Redirect them away from member-area routes.
      final isEditor = auth.user?.role == UserRole.editor;
      const editorAllowed = {
        '/events',
        '/contracts',
        '/profile',
        '/chats',
      };
      const editorAllowedPrefixes = [
        '/events/',
        '/contracts/',
        '/profile/',
        '/chats/',
      ];
      if (loggedIn &&
          approved &&
          isEditor &&
          !isAuthRoute &&
          !isAwaiting &&
          !isLock &&
          !isSplash &&
          !editorAllowed.contains(loc) &&
          !editorAllowedPrefixes.any(loc.startsWith)) {
        return '/events';
      }

      final defaultHome = isEditor ? '/events' : '/';
      if (isSplash) {
        return loggedIn ? (approved ? defaultHome : '/awaiting') : '/login';
      }
      if (!loggedIn && !isAuthRoute) return '/login';
      if (loggedIn && isAuthRoute) {
        return approved ? defaultHome : '/awaiting';
      }
      if (loggedIn && !approved && !isAwaiting) return '/awaiting';
      if (loggedIn && approved && isAwaiting) return defaultHome;
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),
      GoRoute(path: '/awaiting', builder: (_, __) => const AwaitingApprovalScreen()),
      GoRoute(path: '/lock', builder: (_, __) => const BiometricLockScreen()),
      GoRoute(
        path: '/update-required',
        builder: (_, __) => const UpdateRequiredScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (ctx, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/',
              builder: (_, __) => const DirectoryScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/employees', builder: (_, __) => const EmployeesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/events', builder: (_, __) => const EventsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/contracts', builder: (_, __) => const ContractsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/chats', builder: (_, __) => const ChatGroupsScreen()),
          ]),
        ],
      ),

      // Top-level pushes (rendered above the shell)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/member/:id',
        builder: (ctx, st) => MemberDetailScreen(memberId: st.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/chats/new',
        builder: (_, __) => const GroupCreateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/chats/:id',
        builder: (ctx, st) => ChatScreen(
          groupId: st.pathParameters['id']!,
          groupName: (st.extra as String?) ?? 'المحادثة',
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/contracts/new',
        builder: (_, __) => const ContractCreateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/contracts/:id/edit',
        builder: (ctx, st) => ContractCreateScreen(editing: st.extra as dynamic),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/events/new',
        builder: (_, __) => const EventCreateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/events/:id/edit',
        builder: (ctx, st) => EventCreateScreen(editing: st.extra as dynamic),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/events/:id',
        builder: (ctx, st) => EventDetailScreen(eventId: st.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/suggestions',
        builder: (_, __) => const SuggestionsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/suggestions/new',
        builder: (_, __) => const SuggestionCreateScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin/stats',
        builder: (_, __) => const StatsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/board',
        builder: (_, __) => const BoardScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin/suspended',
        builder: (_, __) => const SuspendedMembersScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin/logs',
        builder: (_, __) => const AdminLogsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin/reset-requests',
        builder: (_, __) => const ResetRequestsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/profile/edit',
        builder: (_, __) => const ProfileEditScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/delete-account',
        builder: (_, __) => const DeleteAccountScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/legal/privacy',
        builder: (_, __) => const LegalScreen(type: 'privacy'),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/legal/terms',
        builder: (_, __) => const LegalScreen(type: 'terms'),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin',
        builder: (_, __) => const AdminScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin/members/:id/edit',
        builder: (ctx, st) =>
            AdminMemberEditScreen(memberId: st.pathParameters['id']!),
      ),
    ],
  );
}

class _AuthNotifier extends ChangeNotifier {
  _AuthNotifier(this.ref) {
    ref.listen<AuthState>(authControllerProvider, (_, __) => notifyListeners());
    ref.listen<bool?>(
      onboardingSeenProvider,
      (_, __) => notifyListeners(),
    );
    ref.listen<VersionCheckResult?>(
      versionCheckProvider,
      (_, __) => notifyListeners(),
    );
    ref.listen<bool?>(
      biometricLockProvider,
      (_, __) => notifyListeners(),
    );
  }
  final WidgetRef ref;
}
