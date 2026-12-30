import 'api_service.dart';
import 'api_config.dart';

class StudentService {
  final ApiService _apiService;

  StudentService({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  Future<Map<String, dynamic>> createStudent({
    required String studentId,
    required String fullName,
    int? parentId,
    int? teacherId,
    int? age,
    String? grade,
    String? division,
    String? school,
    List<Map<String, String>> parents = const [],
  }) async {
    return await _apiService.post(
      '${ApiConfig.studentsEndpoint}/',
      body: {
        'student_id': studentId,
        'full_name': fullName,
        'parent_id': parentId,
        'teacher_id': teacherId,
        'age': age,
        'grade': grade,
        'division': division,
        'school': school,
        if (parents.isNotEmpty) 'parents': parents,
      },
    ) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getStudents({
    int skip = 0,
    int limit = 100,
  }) async {
    final response = await _apiService
        .get('${ApiConfig.studentsEndpoint}?skip=$skip&limit=$limit');
    return (response as List?)?.cast<Map<String, dynamic>>() ?? [];
  }

  Future<Map<String, dynamic>> getStudentById(int studentId) async {
    return await _apiService.get('${ApiConfig.studentsEndpoint}/$studentId')
        as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getStudentByExternalId(
      String studentExternalId) async {
    return await _apiService
            .get('${ApiConfig.studentsEndpoint}/by-student-id/$studentExternalId')
        as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateStudent(
    int studentId, {
    String? fullName,
    int? age,
    String? grade,
    String? school,
  }) async {
    final body = <String, dynamic>{};
    if (fullName != null) body['full_name'] = fullName;
    if (age != null) body['age'] = age;
    if (grade != null) body['grade'] = grade;
    if (school != null) body['school'] = school;

    return await _apiService.put(
      '${ApiConfig.studentsEndpoint}/$studentId',
      body: body,
    );
  }

  Future<void> deleteStudent(int studentId) async {
    await _apiService.delete('${ApiConfig.studentsEndpoint}/$studentId');
  }
}
