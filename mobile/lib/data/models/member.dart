class Member {
  final String id;
  final String fullNameAr;
  final String? fullNameEn;
  final String? photoUrl;
  final String judicialRank;
  final String currentCourt;

  final String mobile;
  final String? secondaryMobile;
  final String? homePhone;
  final String? whatsapp;
  final String? emailSecondary;

  final DateTime? birthDate;
  final String? address;
  final String? correspondenceAddress;

  final DateTime? appointmentDate;
  final String? governorate;
  final String? specialization;
  final String? currentPosition;
  final String? workPlace;
  final String? accountingUnit;

  final String? idFrontUrl;
  final String? idBackUrl;
  final String? membershipCardUrl;

  final String? userEmail;
  final String? userId;
  final String? userStatus;
  final String? userNationalId;

  Member({
    required this.id,
    required this.fullNameAr,
    this.fullNameEn,
    this.photoUrl,
    required this.judicialRank,
    required this.currentCourt,
    required this.mobile,
    this.secondaryMobile,
    this.homePhone,
    this.whatsapp,
    this.emailSecondary,
    this.birthDate,
    this.address,
    this.correspondenceAddress,
    this.appointmentDate,
    this.governorate,
    this.specialization,
    this.currentPosition,
    this.workPlace,
    this.accountingUnit,
    this.idFrontUrl,
    this.idBackUrl,
    this.membershipCardUrl,
    this.userEmail,
    this.userId,
    this.userStatus,
    this.userNationalId,
  });

  factory Member.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse(v.toString());
    }

    final user = json['user'] as Map<String, dynamic>?;
    return Member(
      id: json['id'] as String,
      fullNameAr: json['fullNameAr'] as String,
      fullNameEn: json['fullNameEn'] as String?,
      photoUrl: json['photoUrl'] as String?,
      judicialRank: json['judicialRank'] as String,
      currentCourt: json['currentCourt'] as String,
      mobile: json['mobile'] as String,
      secondaryMobile: json['secondaryMobile'] as String?,
      homePhone: json['homePhone'] as String?,
      whatsapp: json['whatsapp'] as String?,
      emailSecondary: json['emailSecondary'] as String?,
      birthDate: parse(json['birthDate']),
      address: json['address'] as String?,
      correspondenceAddress: json['correspondenceAddress'] as String?,
      appointmentDate: parse(json['appointmentDate']),
      governorate: json['governorate'] as String?,
      specialization: json['specialization'] as String?,
      currentPosition: json['currentPosition'] as String?,
      workPlace: json['workPlace'] as String?,
      accountingUnit: json['accountingUnit'] as String?,
      idFrontUrl: json['idFrontUrl'] as String?,
      idBackUrl: json['idBackUrl'] as String?,
      membershipCardUrl: json['membershipCardUrl'] as String?,
      userEmail: user?['email'] as String?,
      userId: user?['id'] as String?,
      userStatus: user?['status'] as String?,
      userNationalId: user?['nationalId'] as String?,
    );
  }
}
