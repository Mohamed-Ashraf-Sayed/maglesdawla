class Employee {
  final String id;
  final String name;
  final String position;
  final String? department;
  final String? phone;
  final String? workHours;
  final String? photoUrl;
  final int order;

  const Employee({
    required this.id,
    required this.name,
    required this.position,
    this.department,
    this.phone,
    this.workHours,
    this.photoUrl,
    this.order = 0,
  });

  factory Employee.fromJson(Map<String, dynamic> json) => Employee(
        id: json['id'] as String,
        name: json['name'] as String,
        position: json['position'] as String,
        department: json['department'] as String?,
        phone: json['phone'] as String?,
        workHours: json['workHours'] as String?,
        photoUrl: json['photoUrl'] as String?,
        order: json['order'] as int? ?? 0,
      );
}
