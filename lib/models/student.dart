import 'user_profile.dart';

/// Model Data Mahasiswa (Tabel: public.students)
class Student {
  final String id;
  final String profileId;
  final String nim;
  final String faculty;
  final String studyProgram;
  final int semester;
  final double gpa;
  final String? phone;
  final String? gender;
  final DateTime? dateOfBirth;
  final String? address;
  final double parentIncome;
  final int dependentsCount;
  final String? economicCondition;
  final String? organization;
  final String? achievements;
  final UserProfile? profile;

  Student({
    required this.id,
    required this.profileId,
    required this.nim,
    required this.faculty,
    required this.studyProgram,
    required this.semester,
    required this.gpa,
    this.phone,
    this.gender,
    this.dateOfBirth,
    this.address,
    this.parentIncome = 0.0,
    this.dependentsCount = 1,
    this.economicCondition,
    this.organization,
    this.achievements,
    this.profile,
  });

  factory Student.fromJson(Map<String, dynamic> json) {
    return Student(
      id: json['id'] as String,
      profileId: json['profile_id'] as String,
      nim: json['nim'] as String? ?? '',
      faculty: json['faculty'] as String? ?? 'Teknologi Informasi',
      studyProgram: json['study_program'] as String? ?? 'Teknik Informatika',
      semester: json['semester'] is int ? json['semester'] : int.tryParse(json['semester'].toString()) ?? 1,
      gpa: json['gpa'] is num ? (json['gpa'] as num).toDouble() : double.tryParse(json['gpa'].toString()) ?? 0.0,
      phone: json['phone'] as String?,
      gender: json['gender'] as String?,
      dateOfBirth: json['date_of_birth'] != null ? DateTime.tryParse(json['date_of_birth'].toString()) : null,
      address: json['address'] as String?,
      parentIncome: json['parent_income'] is num ? (json['parent_income'] as num).toDouble() : double.tryParse(json['parent_income'].toString()) ?? 0.0,
      dependentsCount: json['dependents_count'] is int ? json['dependents_count'] : int.tryParse(json['dependents_count'].toString()) ?? 1,
      economicCondition: json['economic_condition'] as String?,
      organization: json['organization'] as String?,
      achievements: json['achievements'] as String?,
      profile: json['profiles'] != null ? UserProfile.fromJson(json['profiles'] as Map<String, dynamic>) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'profile_id': profileId,
      'nim': nim,
      'faculty': faculty,
      'study_program': studyProgram,
      'semester': semester,
      'gpa': gpa,
      'phone': phone,
      'gender': gender,
      'date_of_birth': dateOfBirth?.toIso8601String().split('T').first,
      'address': address,
      'parent_income': parentIncome,
      'dependents_count': dependentsCount,
      'economic_condition': economicCondition,
      'organization': organization,
      'achievements': achievements,
    };
  }
}
