import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/notification.dart';

class NotificationsRepository {
  final DioClient client;
  NotificationsRepository(this.client);

  Future<List<AppNotification>> list() async {
    final res = await client.dio.get(ApiConstants.notifications);
    return (res.data['items'] as List)
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<UnreadCounts> unreadCount() async {
    final res = await client.dio.get('${ApiConstants.notifications}/unread-count');
    final byTypeRaw = (res.data['byType'] as Map?)?.cast<String, dynamic>() ?? {};
    final byType = byTypeRaw.map((k, v) => MapEntry(k, v as int));
    return UnreadCounts(
      total: res.data['count'] as int? ?? 0,
      byType: byType,
    );
  }

  Future<void> markRead(String id) async {
    await client.dio.patch('${ApiConstants.notifications}/$id/read');
  }

  Future<void> markAllRead({String? type, List<String>? excludeTypes}) async {
    final query = <String, String>{};
    if (type != null) query['type'] = type;
    if (excludeTypes != null && excludeTypes.isNotEmpty) {
      query['excludeTypes'] = excludeTypes.join(',');
    }
    await client.dio.patch(
      '${ApiConstants.notifications}/read-all',
      queryParameters: query.isEmpty ? null : query,
    );
  }

  Future<void> registerDevice(String token, String platform) async {
    await client.dio.post(ApiConstants.devices, data: {
      'token': token,
      'platform': platform,
    });
  }
}

class UnreadCounts {
  final int total;
  final Map<String, int> byType;
  const UnreadCounts({required this.total, required this.byType});

  int get news => byType['NEWS'] ?? 0;
  int get events => byType['EVENT'] ?? 0;
  int get contracts => byType['CONTRACT'] ?? 0;
}
