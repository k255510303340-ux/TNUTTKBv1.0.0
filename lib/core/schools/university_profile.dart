import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';

enum PortalBackendType {
  aqtechEdusoft,
  webPortalOnly,
}

class PortalEndpoints {
  final String loginPath;
  final String semestersPath;
  final String schedulesPath;
  final String examsPath;
  final String tuitionsPath;
  final String gradesPath;

  // Các mô-đun mở rộng (đồng bộ từ TnutConfig)
  final String newsPath;
  final String profilePath;
  final String academicSummaryPath;
  final String curriculumPath;
  final String registrationPath;
  final String trainingPointsPath;
  final String surveyPath;
  final String surveySemestersPath;
  final String receiptsPath;
  final String attendancePath;
  final String oneStopPath;

  const PortalEndpoints({
    this.loginPath = '',
    this.semestersPath = '',
    this.schedulesPath = '/sch/w-locdstkbtuanusertheohocky',
    this.examsPath = '/epm/w-locdslichthisvtheohocky',
    this.tuitionsPath = '',
    this.gradesPath = '/srm/w-locdsdiemsinhvien',
    this.newsPath = '',
    this.profilePath = '',
    this.academicSummaryPath = '',
    this.curriculumPath = '',
    this.registrationPath = '',
    this.trainingPointsPath = '',
    this.surveyPath = '',
    this.surveySemestersPath = '',
    this.receiptsPath = '',
    this.attendancePath = '',
    this.oneStopPath = '',
  });

  PortalEndpoints copyWith({
    String? loginPath,
    String? semestersPath,
    String? schedulesPath,
    String? examsPath,
    String? tuitionsPath,
    String? gradesPath,
    String? newsPath,
    String? profilePath,
    String? academicSummaryPath,
    String? curriculumPath,
    String? registrationPath,
    String? trainingPointsPath,
    String? surveyPath,
    String? surveySemestersPath,
    String? receiptsPath,
    String? attendancePath,
    String? oneStopPath,
  }) {
    return PortalEndpoints(
      loginPath: loginPath ?? this.loginPath,
      semestersPath: semestersPath ?? this.semestersPath,
      schedulesPath: schedulesPath ?? this.schedulesPath,
      examsPath: examsPath ?? this.examsPath,
      tuitionsPath: tuitionsPath ?? this.tuitionsPath,
      gradesPath: gradesPath ?? this.gradesPath,
      newsPath: newsPath ?? this.newsPath,
      profilePath: profilePath ?? this.profilePath,
      academicSummaryPath: academicSummaryPath ?? this.academicSummaryPath,
      curriculumPath: curriculumPath ?? this.curriculumPath,
      registrationPath: registrationPath ?? this.registrationPath,
      trainingPointsPath: trainingPointsPath ?? this.trainingPointsPath,
      surveyPath: surveyPath ?? this.surveyPath,
      surveySemestersPath: surveySemestersPath ?? this.surveySemestersPath,
      receiptsPath: receiptsPath ?? this.receiptsPath,
      attendancePath: attendancePath ?? this.attendancePath,
      oneStopPath: oneStopPath ?? this.oneStopPath,
    );
  }

  String pathForModule(String moduleId) {
    return switch (moduleId) {
      'news' => newsPath,
      'profile' => profilePath,
      'academic_summary' => academicSummaryPath,
      'curriculum' => curriculumPath,
      'registration' => registrationPath,
      'training_points' => trainingPointsPath,
      'survey' => surveyPath,
      'survey_semesters' => surveySemestersPath,
      'receipts' => receiptsPath,
      'attendance' => attendancePath,
      'one_stop' => oneStopPath,
      _ => '',
    };
  }

  PortalEndpoints withModulePath(String moduleId, String path) {
    final clean = path.trim();
    return switch (moduleId) {
      'news' => copyWith(newsPath: clean),
      'profile' => copyWith(profilePath: clean),
      'academic_summary' => copyWith(academicSummaryPath: clean),
      'curriculum' => copyWith(curriculumPath: clean),
      'registration' => copyWith(registrationPath: clean),
      'training_points' => copyWith(trainingPointsPath: clean),
      'survey' => copyWith(surveyPath: clean),
      'survey_semesters' => copyWith(surveySemestersPath: clean),
      'receipts' => copyWith(receiptsPath: clean),
      'attendance' => copyWith(attendancePath: clean),
      'one_stop' => copyWith(oneStopPath: clean),
      _ => this,
    };
  }

  Map<String, dynamic> toJson() => {
        'loginPath': loginPath,
        'semestersPath': semestersPath,
        'schedulesPath': schedulesPath,
        'examsPath': examsPath,
        'tuitionsPath': tuitionsPath,
        'gradesPath': gradesPath,
        'newsPath': newsPath,
        'profilePath': profilePath,
        'academicSummaryPath': academicSummaryPath,
        'curriculumPath': curriculumPath,
        'registrationPath': registrationPath,
        'trainingPointsPath': trainingPointsPath,
        'surveyPath': surveyPath,
        'surveySemestersPath': surveySemestersPath,
        'receiptsPath': receiptsPath,
        'attendancePath': attendancePath,
        'oneStopPath': oneStopPath,
      };

  factory PortalEndpoints.fromJson(Map<String, dynamic> json) {
    return PortalEndpoints(
      loginPath: (json['loginPath'] ?? '').toString(),
      semestersPath: (json['semestersPath'] ?? '').toString(),
      schedulesPath: (json['schedulesPath'] ?? '').toString(),
      examsPath: (json['examsPath'] ?? '').toString(),
      tuitionsPath: (json['tuitionsPath'] ?? '').toString(),
      gradesPath: (json['gradesPath'] ?? '').toString(),
      newsPath: (json['newsPath'] ?? '').toString(),
      profilePath: (json['profilePath'] ?? '').toString(),
      academicSummaryPath: (json['academicSummaryPath'] ?? '').toString(),
      curriculumPath: (json['curriculumPath'] ?? '').toString(),
      registrationPath: (json['registrationPath'] ?? '').toString(),
      trainingPointsPath: (json['trainingPointsPath'] ?? '').toString(),
      surveyPath: (json['surveyPath'] ?? '').toString(),
      surveySemestersPath: (json['surveySemestersPath'] ?? '').toString(),
      receiptsPath: (json['receiptsPath'] ?? '').toString(),
      attendancePath: (json['attendancePath'] ?? '').toString(),
      oneStopPath: (json['oneStopPath'] ?? '').toString(),
    );
  }
}

class UniversityProfile {
  final String id;
  final String shortName;
  final String fullName;
  final String baseUrl;
  final String apiPrefix;
  final PortalBackendType backendType;
  final int accentColorValue;
  final PortalEndpoints endpoints;
  final bool isCustom;

  const UniversityProfile({
    required this.id,
    required this.shortName,
    required this.fullName,
    required this.baseUrl,
    this.apiPrefix = '/api',
    this.backendType = PortalBackendType.aqtechEdusoft,
    this.accentColorValue = 0xFF2563EB,
    this.endpoints = const PortalEndpoints(),
    this.isCustom = false,
  });

  Color get accentColor => Color(accentColorValue);

  String get normalizedBaseUrl => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  String get apiBaseUrl => '$normalizedBaseUrl$apiPrefix';

  bool isExternalEndpoint(String path) => TnutConfig.isExternalUrl(path);

  String fullApiUrl(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (isExternalEndpoint(trimmed)) {
      return trimmed;
    }
    final clean = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$apiBaseUrl$clean';
  }

  UniversityProfile copyWith({
    String? id,
    String? shortName,
    String? fullName,
    String? baseUrl,
    String? apiPrefix,
    PortalBackendType? backendType,
    int? accentColorValue,
    PortalEndpoints? endpoints,
    bool? isCustom,
  }) {
    return UniversityProfile(
      id: id ?? this.id,
      shortName: shortName ?? this.shortName,
      fullName: fullName ?? this.fullName,
      baseUrl: baseUrl ?? this.baseUrl,
      apiPrefix: apiPrefix ?? this.apiPrefix,
      backendType: backendType ?? this.backendType,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      endpoints: endpoints ?? this.endpoints,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'shortName': shortName,
        'fullName': fullName,
        'baseUrl': normalizedBaseUrl,
        'apiPrefix': apiPrefix,
        'backendType': backendType.name,
        'accentColorValue': accentColorValue,
        'endpoints': endpoints.toJson(),
        'isCustom': isCustom,
      };

  factory UniversityProfile.fromJson(Map<String, dynamic> json) {
    final rawType = (json['backendType'] ?? '').toString();
    final type = rawType == PortalBackendType.webPortalOnly.name
        ? PortalBackendType.webPortalOnly
        : PortalBackendType.aqtechEdusoft;

    return UniversityProfile(
      id: (json['id'] ?? '').toString(),
      shortName: (json['shortName'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      baseUrl: (json['baseUrl'] ?? '').toString(),
      apiPrefix: (json['apiPrefix'] ?? '/api').toString(),
      backendType: type,
      accentColorValue: json['accentColorValue'] is int
          ? json['accentColorValue'] as int
          : 0xFF2563EB,
      endpoints: json['endpoints'] is Map<String, dynamic>
          ? PortalEndpoints.fromJson(json['endpoints'] as Map<String, dynamic>)
          : const PortalEndpoints(),
      isCustom: json['isCustom'] == true,
    );
  }
}

class SchoolRegistry {
  static const UniversityProfile tnut = UniversityProfile(
    id: 'tnut',
    shortName: 'TNUT',
    fullName: 'ĐH Kỹ thuật Công nghiệp Thái Nguyên',
    baseUrl: TnutConfig.baseUrl,
    apiPrefix: TnutConfig.apiPrefix,
    backendType: PortalBackendType.aqtechEdusoft,
    accentColorValue: 0xFF1D4ED8,
    endpoints: PortalEndpoints(
      loginPath: TnutConfig.loginPath,
      semestersPath: TnutConfig.semestersPath,
      schedulesPath: TnutConfig.schedulesPath,
      examsPath: TnutConfig.examsPath,
      tuitionsPath: TnutConfig.tuitionsPath,
      gradesPath: TnutConfig.gradesPath,
      newsPath: TnutConfig.newsPath,
      profilePath: TnutConfig.profilePath,
      academicSummaryPath: TnutConfig.academicSummaryPath,
      curriculumPath: TnutConfig.curriculumPath,
      registrationPath: TnutConfig.registrationPath,
      trainingPointsPath: TnutConfig.trainingPointsApiUrl,
      surveyPath: TnutConfig.surveyPath,
      surveySemestersPath: TnutConfig.surveySemestersPath,
      receiptsPath: TnutConfig.receiptsPath,
      attendancePath: TnutConfig.attendancePath,
      oneStopPath: TnutConfig.oneStopPath,
    ),
  );

  static const List<UniversityProfile> builtInSchools = [tnut];
}

class MultiSchoolState {
  final List<UniversityProfile> schools;
  final UniversityProfile? activeSchool;
  final bool loaded;

  const MultiSchoolState({
    this.schools = SchoolRegistry.builtInSchools,
    this.activeSchool,
    this.loaded = false,
  });

  MultiSchoolState copyWith({
    List<UniversityProfile>? schools,
    UniversityProfile? activeSchool,
    bool clearActive = false,
    bool? loaded,
  }) {
    return MultiSchoolState(
      schools: schools ?? this.schools,
      activeSchool: clearActive ? null : (activeSchool ?? this.activeSchool),
      loaded: loaded ?? this.loaded,
    );
  }
}

class MultiSchoolNotifier extends StateNotifier<MultiSchoolState> {
  static const _keyCustomSchools = 'custom_university_profiles_v1';
  static const _keyActiveSchoolId = 'active_university_id_v1';
  static const _keyEndpointOverrides = 'extended_endpoint_overrides_v1';

  MultiSchoolNotifier() : super(const MultiSchoolState()) {
    _load();
  }

  PortalEndpoints _applyOverridePatch(
    PortalEndpoints base,
    Map<String, dynamic> patch,
  ) {
    var updated = base;
    for (final entry in patch.entries) {
      final value = (entry.value ?? '').toString().trim();
      if (value.isNotEmpty) {
        updated = updated.withModulePath(entry.key, value);
      }
    }
    return updated;
  }

  Future<Map<String, dynamic>> _readOverrides(SharedPreferences prefs) async {
    final raw = prefs.getString(_keyEndpointOverrides);
    if (raw == null || raw.isEmpty) {
      return {};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {}
    return {};
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_keyCustomSchools) ?? const [];
    final overrides = await _readOverrides(prefs);

    final custom = <UniversityProfile>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final school = UniversityProfile.fromJson(decoded);
          if (school.id.isNotEmpty && school.baseUrl.isNotEmpty) {
            custom.add(school);
          }
        }
      } catch (_) {}
    }

    final mergedRaw = [...SchoolRegistry.builtInSchools, ...custom];
    final merged = mergedRaw.map((school) {
      final patch = overrides[school.id];
      if (patch is Map<String, dynamic>) {
        return school.copyWith(
          endpoints: _applyOverridePatch(school.endpoints, patch),
        );
      }
      return school;
    }).toList();

    final activeId = prefs.getString(_keyActiveSchoolId);
    UniversityProfile? active;
    if (activeId != null) {
      for (final s in merged) {
        if (s.id == activeId) {
          active = s;
          break;
        }
      }
    }

    if (!mounted) {
      return;
    }
    state = state.copyWith(
      schools: merged,
      activeSchool: active ?? merged.first,
      loaded: true,
    );
  }

  Future<void> selectSchool(UniversityProfile school) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyActiveSchoolId, school.id);
    if (!mounted) {
      return;
    }
    state = state.copyWith(activeSchool: school);
  }

  Future<void> updateModuleEndpoint({
    required String schoolId,
    required String moduleId,
    required String path,
  }) async {
    final cleanPath = path.trim();
    final prefs = await SharedPreferences.getInstance();
    final overrides = await _readOverrides(prefs);
    final schoolPatch = overrides[schoolId] is Map<String, dynamic>
        ? Map<String, dynamic>.from(overrides[schoolId] as Map<String, dynamic>)
        : <String, dynamic>{};

    if (cleanPath.isEmpty) {
      schoolPatch.remove(moduleId);
      if (schoolPatch.isEmpty) {
        overrides.remove(schoolId);
      } else {
        overrides[schoolId] = schoolPatch;
      }
    } else {
      schoolPatch[moduleId] = cleanPath;
      overrides[schoolId] = schoolPatch;
    }
    await prefs.setString(_keyEndpointOverrides, jsonEncode(overrides));

    final updatedList = state.schools.map((s) {
      if (s.id != schoolId) {
        return s;
      }
      final fallbackBase = s.id == SchoolRegistry.tnut.id ||
              s.backendType == PortalBackendType.aqtechEdusoft
          ? SchoolRegistry.tnut.endpoints
          : const PortalEndpoints();
      final nextPath =
          cleanPath.isEmpty ? fallbackBase.pathForModule(moduleId) : cleanPath;
      return s.copyWith(
        endpoints: s.endpoints.withModulePath(moduleId, nextPath),
      );
    }).toList();

    UniversityProfile? updatedActive = state.activeSchool;
    if (updatedActive?.id == schoolId) {
      for (final s in updatedList) {
        if (s.id == schoolId) {
          updatedActive = s;
          break;
        }
      }
    }

    if (mounted) {
      state = state.copyWith(schools: updatedList, activeSchool: updatedActive);
    }
  }

  Future<UniversityProfile> addCustomSchool({
    required String shortName,
    required String fullName,
    required String baseUrl,
    required PortalBackendType backendType,
    int accentColorValue = 0xFF0EA5E9,
  }) async {
    final cleanUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final profile = UniversityProfile(
      id: id,
      shortName: shortName.trim().toUpperCase(),
      fullName: fullName.trim(),
      baseUrl: cleanUrl,
      backendType: backendType,
      accentColorValue: accentColorValue,
      isCustom: true,
      endpoints: backendType == PortalBackendType.aqtechEdusoft
          ? SchoolRegistry.tnut.endpoints
          : const PortalEndpoints(),
    );

    final updated = [...state.schools, profile];
    await _persistCustom(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyActiveSchoolId, profile.id);

    if (mounted) {
      state = state.copyWith(schools: updated, activeSchool: profile);
    }
    return profile;
  }

  Future<void> removeCustomSchool(String id) async {
    final updated =
        state.schools.where((s) => !(s.isCustom && s.id == id)).toList();
    await _persistCustom(updated);

    final prefs = await SharedPreferences.getInstance();
    final overrides = await _readOverrides(prefs);
    if (overrides.remove(id) != null) {
      await prefs.setString(_keyEndpointOverrides, jsonEncode(overrides));
    }

    final fallback = state.activeSchool?.id == id
        ? (updated.isNotEmpty ? updated.first : SchoolRegistry.tnut)
        : state.activeSchool;
    if (mounted) {
      state = state.copyWith(schools: updated, activeSchool: fallback);
    }
  }

  Future<void> _persistCustom(List<UniversityProfile> all) async {
    final prefs = await SharedPreferences.getInstance();
    final customOnly = all
        .where((s) => s.isCustom)
        .map((s) => jsonEncode(s.toJson()))
        .toList();
    await prefs.setStringList(_keyCustomSchools, customOnly);
  }
}

final multiSchoolProvider =
    StateNotifierProvider<MultiSchoolNotifier, MultiSchoolState>(
  (ref) => MultiSchoolNotifier(),
);

final glassThemeModeProvider = StateProvider<ThemeMode>(
  (ref) => ThemeMode.light,
);