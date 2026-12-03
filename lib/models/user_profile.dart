import 'dart:convert';

class UserProfile {
  final int? id;
  final String nickname;
  final String? avatarPath;
  final List<String> diseases;
  final String? deepseekApiKey;
  final String? occupation;
  final String? userType; // 'patient' | 'professional'
  final String? recoveryStatus; // 'active' | 'recovering' | 'stopped'
  final List<String> specialties;
  final String? hospital;
  final String? realName;
  final String? title;
  final int idVerified;
  final int licenseVerified;
  final int professionalApproved;
  // Professional (从业者) verification — done in 我的 tab, not onboarding.
  final String? idCardFront;
  final String? idCardBack;
  final String? licensePath;
  final String profVerifyStatus; // 'none' | 'submitted' | 'verified'
  // Creator-center (创作者中心) real-name verification.
  final String? realnameFront;
  final String? realnameBack;
  final String realnameStatus; // 'none' | 'submitted'
  final String? region;
  final DateTime createdAt;

  const UserProfile({
    this.id,
    required this.nickname,
    this.avatarPath,
    this.diseases = const [],
    this.deepseekApiKey,
    this.occupation,
    this.userType = 'patient',
    this.recoveryStatus,
    this.specialties = const [],
    this.hospital,
    this.realName,
    this.title,
    this.idVerified = 0,
    this.licenseVerified = 0,
    this.professionalApproved = 0,
    this.idCardFront,
    this.idCardBack,
    this.licensePath,
    this.profVerifyStatus = 'none',
    this.realnameFront,
    this.realnameBack,
    this.realnameStatus = 'none',
    this.region,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'nickname': nickname,
        'avatar_path': avatarPath,
        'diseases': jsonEncode(diseases),
        'deepseek_api_key': deepseekApiKey,
        'occupation': occupation,
        'user_type': userType,
        'recovery_status': recoveryStatus,
        'specialties': jsonEncode(specialties),
        'hospital': hospital,
        'real_name': realName,
        'title': title,
        'id_verified': idVerified,
        'license_verified': licenseVerified,
        'professional_approved': professionalApproved,
        'id_card_front': idCardFront,
        'id_card_back': idCardBack,
        'license_path': licensePath,
        'prof_verify_status': profVerifyStatus,
        'realname_front': realnameFront,
        'realname_back': realnameBack,
        'realname_status': realnameStatus,
        'region': region,
        'created_at': createdAt.toIso8601String(),
      };

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        id: map['id'],
        nickname: map['nickname'] ?? '帆儿',
        avatarPath: map['avatar_path'],
        diseases: _decodeList(map['diseases']),
        deepseekApiKey: map['deepseek_api_key'],
        occupation: map['occupation'],
        userType: map['user_type'] ?? 'patient',
        recoveryStatus: map['recovery_status'],
        specialties: _decodeList(map['specialties']),
        hospital: map['hospital'],
        realName: map['real_name'],
        title: map['title'],
        idVerified: map['id_verified'] ?? 0,
        licenseVerified: map['license_verified'] ?? 0,
        professionalApproved: map['professional_approved'] ?? 0,
        idCardFront: map['id_card_front'],
        idCardBack: map['id_card_back'],
        licensePath: map['license_path'],
        profVerifyStatus: map['prof_verify_status'] ?? 'none',
        realnameFront: map['realname_front'],
        realnameBack: map['realname_back'],
        realnameStatus: map['realname_status'] ?? 'none',
        region: map['region'],
        createdAt: DateTime.parse(map['created_at']),
      );

  static List<String> _decodeList(dynamic value) {
    if (value == null) return [];
    try {
      final decoded = jsonDecode(value as String);
      return List<String>.from(decoded as List);
    } catch (_) {
      return [];
    }
  }

  UserProfile copyWith({
    int? id,
    String? nickname,
    String? avatarPath,
    List<String>? diseases,
    String? deepseekApiKey,
    String? occupation,
    String? userType,
    String? recoveryStatus,
    List<String>? specialties,
    String? hospital,
    String? realName,
    String? title,
    int? idVerified,
    int? licenseVerified,
    int? professionalApproved,
    String? idCardFront,
    String? idCardBack,
    String? licensePath,
    String? profVerifyStatus,
    String? realnameFront,
    String? realnameBack,
    String? realnameStatus,
    String? region,
  }) =>
      UserProfile(
        id: id ?? this.id,
        nickname: nickname ?? this.nickname,
        avatarPath: avatarPath ?? this.avatarPath,
        diseases: diseases ?? this.diseases,
        deepseekApiKey: deepseekApiKey ?? this.deepseekApiKey,
        occupation: occupation ?? this.occupation,
        userType: userType ?? this.userType,
        recoveryStatus: recoveryStatus ?? this.recoveryStatus,
        specialties: specialties ?? this.specialties,
        hospital: hospital ?? this.hospital,
        realName: realName ?? this.realName,
        title: title ?? this.title,
        idVerified: idVerified ?? this.idVerified,
        licenseVerified: licenseVerified ?? this.licenseVerified,
        professionalApproved: professionalApproved ?? this.professionalApproved,
        idCardFront: idCardFront ?? this.idCardFront,
        idCardBack: idCardBack ?? this.idCardBack,
        licensePath: licensePath ?? this.licensePath,
        profVerifyStatus: profVerifyStatus ?? this.profVerifyStatus,
        realnameFront: realnameFront ?? this.realnameFront,
        realnameBack: realnameBack ?? this.realnameBack,
        realnameStatus: realnameStatus ?? this.realnameStatus,
        region: region ?? this.region,
        createdAt: createdAt,
      );
}
