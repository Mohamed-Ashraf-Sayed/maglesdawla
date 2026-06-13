import 'package:dio/dio.dart';
import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/upload_helpers.dart';
import '../models/chat_group.dart';
import '../models/chat_message.dart';

class ChatRepository {
  final DioClient client;
  ChatRepository(this.client);

  Future<List<ChatGroup>> listGroups() async {
    final res = await client.dio.get(ApiConstants.chatGroups);
    return (res.data['items'] as List)
        .map((e) => ChatGroup.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatGroupDetail> getGroup(String id) async {
    final res = await client.dio.get(ApiConstants.chatGroup(id));
    return ChatGroupDetail.fromJson(res.data['group'] as Map<String, dynamic>);
  }

  // Admin: create a group with selected directory members (Member ids).
  Future<ChatGroup> createGroup({
    required String name,
    String? description,
    required List<String> memberIds,
  }) async {
    final res = await client.dio.post(ApiConstants.chatGroups, data: {
      'name': name,
      if (description != null && description.isNotEmpty)
        'description': description,
      'memberIds': memberIds,
    });
    return ChatGroup.fromJson(res.data['group'] as Map<String, dynamic>);
  }

  Future<void> updateGroup(String id, {String? name, String? description}) async {
    await client.dio.patch(ApiConstants.chatGroup(id), data: {
      if (name != null) 'name': name,
      if (description != null) 'description': description,
    });
  }

  Future<void> deleteGroup(String id) async {
    await client.dio.delete(ApiConstants.chatGroup(id));
  }

  Future<void> addMembers(String id, List<String> memberIds) async {
    await client.dio
        .post(ApiConstants.chatGroupMembers(id), data: {'memberIds': memberIds});
  }

  Future<void> removeMember(String groupId, String userId) async {
    await client.dio.delete(ApiConstants.chatGroupMember(groupId, userId));
  }

  // Returns messages in chronological order (oldest first).
  Future<List<ChatMessage>> messages(
    String groupId, {
    DateTime? before,
    int limit = 30,
  }) async {
    final res = await client.dio.get(
      ApiConstants.chatMessages(groupId),
      queryParameters: {
        'limit': limit,
        if (before != null) 'before': before.toUtc().toIso8601String(),
      },
    );
    return (res.data['items'] as List)
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatMessage> sendMessage(
    String groupId, {
    String? body,
    String? attachmentUrl,
    String? attachmentType,
    String? attachmentName,
  }) async {
    final res = await client.dio.post(
      ApiConstants.chatMessages(groupId),
      data: {
        if (body != null && body.isNotEmpty) 'body': body,
        if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
        if (attachmentType != null) 'attachmentType': attachmentType,
        if (attachmentName != null) 'attachmentName': attachmentName,
      },
    );
    return ChatMessage.fromJson(res.data['message'] as Map<String, dynamic>);
  }

  // Uploads an image or PDF; returns {url, type, name}.
  Future<Map<String, String>> uploadAttachment(
    String filePath, {
    required bool isPdf,
  }) async {
    final name = filePath.split('/').last;
    final MultipartFile file = isPdf
        ? await MultipartFile.fromFile(filePath, filename: name)
        : await imageMultipart(filePath);
    final form = FormData.fromMap({'file': file});
    final res = await client.dio.post(ApiConstants.chatUpload, data: form);
    return {
      'url': res.data['url'] as String,
      'type': res.data['type'] as String,
      'name': (res.data['name'] as String?) ?? name,
    };
  }

  Future<void> markRead(String groupId) async {
    await client.dio.post(ApiConstants.chatRead(groupId));
  }
}
