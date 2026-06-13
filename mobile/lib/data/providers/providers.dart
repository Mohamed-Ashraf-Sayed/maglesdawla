import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/dio_client.dart';
import '../repositories/auth_repository.dart';
import '../repositories/members_repository.dart';
import '../repositories/notifications_repository.dart';
import '../repositories/contracts_repository.dart';
import '../repositories/events_repository.dart';
import '../repositories/suggestions_repository.dart';
import '../repositories/admin_repository.dart';
import '../repositories/board_repository.dart';
import '../repositories/employees_repository.dart';
import '../repositories/chat_repository.dart';
import '../services/chat_socket.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final dioClientProvider = Provider<DioClient>((ref) {
  final client = DioClient(ref.watch(tokenStorageProvider));
  // Wired by main.dart bootstrap to invalidate auth on permanent refresh failure
  return client;
});

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioClientProvider), ref.watch(tokenStorageProvider)),
);

final membersRepositoryProvider = Provider<MembersRepository>(
  (ref) => MembersRepository(ref.watch(dioClientProvider)),
);

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(dioClientProvider)),
);

final contractsRepositoryProvider = Provider<ContractsRepository>(
  (ref) => ContractsRepository(ref.watch(dioClientProvider)),
);

final eventsRepositoryProvider = Provider<EventsRepository>(
  (ref) => EventsRepository(ref.watch(dioClientProvider)),
);

final suggestionsRepositoryProvider = Provider<SuggestionsRepository>(
  (ref) => SuggestionsRepository(ref.watch(dioClientProvider)),
);

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(dioClientProvider)),
);

final boardRepositoryProvider = Provider<BoardRepository>(
  (ref) => BoardRepository(ref.watch(dioClientProvider)),
);

final employeesRepositoryProvider = Provider<EmployeesRepository>(
  (ref) => EmployeesRepository(ref.watch(dioClientProvider)),
);

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(dioClientProvider)),
);

/// Single shared Socket.io connection for real-time chat.
final chatSocketProvider = Provider<ChatSocket>((ref) {
  final socket = ChatSocket(ref.watch(tokenStorageProvider));
  ref.onDispose(socket.dispose);
  return socket;
});

/// Polls for unread notifications count every 30 seconds.
final unreadCountProvider = StreamProvider.autoDispose<UnreadCounts>((ref) async* {
  final repo = ref.watch(notificationsRepositoryProvider);
  while (true) {
    try {
      yield await repo.unreadCount();
    } catch (_) {
      yield const UnreadCounts(total: 0, byType: {});
    }
    await Future.delayed(const Duration(seconds: 30));
  }
});

/// Pending password-reset-request count (for the admin panel badge).
final resetRequestsCountProvider = FutureProvider.autoDispose<int>((ref) async {
  try {
    return await ref.read(adminRepositoryProvider).resetRequestsCount();
  } catch (_) {
    return 0;
  }
});

/// Lightweight chat summary: unread total + whether the user is in any group.
/// Polled every 8s so the chat tab shows/hides and the badge updates live while
/// the app is open (e.g. when an admin adds the user to a group) — no restart.
class ChatSummary {
  final int unread;
  final bool hasGroups;
  const ChatSummary({this.unread = 0, this.hasGroups = false});
}

final chatSummaryProvider = StreamProvider.autoDispose<ChatSummary>((ref) async* {
  final repo = ref.watch(chatRepositoryProvider);
  while (true) {
    try {
      final groups = await repo.listGroups();
      yield ChatSummary(
        unread: groups.fold<int>(0, (sum, g) => sum + g.unreadCount),
        hasGroups: groups.isNotEmpty,
      );
    } catch (_) {
      yield const ChatSummary();
    }
    await Future.delayed(const Duration(seconds: 8));
  }
});
