import 'api_service.dart';
import 'api_config.dart';

class InterventionService {
  final ApiService _apiService;

  InterventionService({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  Future<List<Map<String, dynamic>>> getInterventions({String? category}) async {
    String endpoint = ApiConfig.interventionsEndpoint;
    if (category != null) {
      endpoint += '?category=$category';
    }
    final response = await _apiService.get(endpoint);
    return (response as List?)?.cast<Map<String, dynamic>>() ?? [];
  }

  Future<Map<String, dynamic>> getInterventionById(int interventionId) async {
    return await _apiService
            .get('${ApiConfig.interventionsEndpoint}/$interventionId')
        as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createIntervention({
    required String title,
    required String description,
    required String category,
    String difficultyLevel = 'beginner',
    int ageRangeMin = 5,
    int ageRangeMax = 14,
    String? gradeLevels,
    int durationMinutes = 15,
    String? instructions,
    String? materialsNeeded,
    String? learningObjectives,
  }) async {
    return await _apiService.post(
      ApiConfig.interventionsEndpoint,
      body: {
        'title': title,
        'description': description,
        'category': category,
        'difficulty_level': difficultyLevel,
        'age_range_min': ageRangeMin,
        'age_range_max': ageRangeMax,
        'grade_levels': gradeLevels,
        'duration_minutes': durationMinutes,
        'instructions': instructions,
        'materials_needed': materialsNeeded,
        'learning_objectives': learningObjectives,
      },
    ) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getRecommendations({
    String? studentId,
    int? studentAge,
    String? studentGrade,
    required List<String> topFeatures,
    required String riskLevel,
  }) async {
    return await _apiService.post(
      '${ApiConfig.interventionsEndpoint}/recommend',
      body: {
        'student_id': ?studentId,
        'student_age': ?studentAge,
        'student_grade': ?studentGrade,
        'top_features': topFeatures,
        'risk_level': riskLevel,
      },
    ) as Map<String, dynamic>;
  }
}
