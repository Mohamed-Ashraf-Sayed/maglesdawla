import 'package:dio/dio.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/upload_helpers.dart';
import '../models/board_member.dart';

class BoardRepository {
  final DioClient client;
  BoardRepository(this.client);

  Future<List<BoardMember>> list() async {
    final res = await client.dio.get('/board');
    return (res.data['items'] as List)
        .map((e) => BoardMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<BoardMember> create({
    required String name,
    required String clubRole,
    String? courtRole,
    String? photoUrl,
    int order = 0,
  }) async {
    final res = await client.dio.post('/board', data: {
      'name': name,
      'clubRole': clubRole,
      if (courtRole != null) 'courtRole': courtRole,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'order': order,
    });
    return BoardMember.fromJson(res.data['item'] as Map<String, dynamic>);
  }

  Future<BoardMember> update(
    String id, {
    String? name,
    String? clubRole,
    String? courtRole,
    String? photoUrl,
    int? order,
  }) async {
    final res = await client.dio.patch('/board/$id', data: {
      if (name != null) 'name': name,
      if (clubRole != null) 'clubRole': clubRole,
      if (courtRole != null) 'courtRole': courtRole,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (order != null) 'order': order,
    });
    return BoardMember.fromJson(res.data['item'] as Map<String, dynamic>);
  }

  Future<void> remove(String id) async {
    await client.dio.delete('/board/$id');
  }

  Future<String> uploadPhoto(String filePath) async {
    final form = FormData.fromMap({
      'image': await imageMultipart(filePath),
    });
    final res = await client.dio.post('/board/upload-photo', data: form);
    return res.data['url'] as String;
  }
}
