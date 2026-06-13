import 'package:dio/dio.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/upload_helpers.dart';
import '../models/employee.dart';

class EmployeesRepository {
  final DioClient client;
  EmployeesRepository(this.client);

  Future<List<Employee>> list() async {
    final res = await client.dio.get('/employees');
    return (res.data['items'] as List)
        .map((e) => Employee.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Employee> create({
    required String name,
    required String position,
    String? department,
    String? phone,
    String? workHours,
    String? photoUrl,
    int order = 0,
  }) async {
    final res = await client.dio.post('/employees', data: {
      'name': name,
      'position': position,
      if (department != null) 'department': department,
      if (phone != null) 'phone': phone,
      if (workHours != null) 'workHours': workHours,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'order': order,
    });
    return Employee.fromJson(res.data['item'] as Map<String, dynamic>);
  }

  Future<Employee> update(
    String id, {
    String? name,
    String? position,
    String? department,
    String? phone,
    String? workHours,
    String? photoUrl,
    int? order,
  }) async {
    final res = await client.dio.patch('/employees/$id', data: {
      if (name != null) 'name': name,
      if (position != null) 'position': position,
      if (department != null) 'department': department,
      if (phone != null) 'phone': phone,
      if (workHours != null) 'workHours': workHours,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (order != null) 'order': order,
    });
    return Employee.fromJson(res.data['item'] as Map<String, dynamic>);
  }

  Future<void> remove(String id) async {
    await client.dio.delete('/employees/$id');
  }

  Future<String> uploadPhoto(String filePath) async {
    final form = FormData.fromMap({
      'image': await imageMultipart(filePath),
    });
    final res = await client.dio.post('/employees/upload-photo', data: form);
    return res.data['url'] as String;
  }
}
