class TrainingActivitySessionCache {
  TrainingActivitySessionCache._();

  static const Duration defaultTtl = Duration(minutes: 25);

  static String? _studentId;
  static String? _portalBaseUrl;
  static String? _lastLandingUrl;
  static DateTime? _authenticatedAt;

  static bool hasDifferentUser({
    required String studentId,
    required String portalBaseUrl,
  }) {
    if (_studentId == null || _studentId!.isEmpty) return false;
    return _studentId != studentId.trim() ||
        _portalBaseUrl != _normalizeBase(portalBaseUrl);
  }

  static String? getValidLandingUrl({
    required String studentId,
    required String portalBaseUrl,
    Duration ttl = defaultTtl,
  }) {
    final normUser = studentId.trim();
    if (normUser.isEmpty) return null;
    if (_studentId != normUser ||
        _portalBaseUrl != _normalizeBase(portalBaseUrl)) {
      return null;
    }
    final url = _lastLandingUrl;
    final at = _authenticatedAt;
    if (url == null || url.isEmpty || at == null) return null;
    if (DateTime.now().difference(at) > ttl) {
      _lastLandingUrl = null;
      _authenticatedAt = null;
      return null;
    }
    return url;
  }

  static void save({
    required String studentId,
    required String portalBaseUrl,
    required String landingUrl,
  }) {
    final normUser = studentId.trim();
    final trimmedUrl = landingUrl.trim();
    if (normUser.isEmpty || trimmedUrl.isEmpty) return;
    _studentId = normUser;
    _portalBaseUrl = _normalizeBase(portalBaseUrl);
    _lastLandingUrl = trimmedUrl;
    _authenticatedAt = DateTime.now();
  }

  static void clear() {
    _studentId = null;
    _portalBaseUrl = null;
    _lastLandingUrl = null;
    _authenticatedAt = null;
  }

  static String _normalizeBase(String raw) {
    return raw.trim().toLowerCase().replaceAll(RegExp(r'/+$'), '');
  }
}