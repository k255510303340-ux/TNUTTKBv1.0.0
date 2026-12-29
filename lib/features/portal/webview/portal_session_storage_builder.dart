import 'dart:convert';

class PortalSessionStorageBuilder {
  PortalSessionStorageBuilder._();

  static Map<String, String> buildSessionStorage({
    required String accessToken,
    String studentId = '',
    String fullName = '',
    String schoolCode = 'CNTN',
  }) {
    final token = accessToken.trim();
    if (token.isEmpty) return const {};

    final claims = _decodeJwtPayload(token);
    final nowUtc = DateTime.now().toUtc();

    final iatNum = claims['iat'];
    final issuedUtc = iatNum is num
        ? DateTime.fromMillisecondsSinceEpoch(
            (iatNum * 1000).round(),
            isUtc: true,
          )
        : nowUtc;

    final expNum = claims['exp'];
    final expiryUtc = expNum is num
        ? DateTime.fromMillisecondsSinceEpoch(
            (expNum * 1000).round(),
            isUtc: true,
          )
        : nowUtc.add(const Duration(hours: 2));

    final remainingSec =
        expiryUtc.difference(nowUtc).inSeconds.clamp(60, 86400);

    final resolvedUser = studentId.trim().isNotEmpty
        ? studentId.trim()
        : _firstNonEmpty(claims, const [
            'unique_name',
            'userName',
            'username',
            'sub',
            'nameid',
          ]);

    final resolvedId = _firstNonEmpty(claims, const [
      'nameid',
      'id',
      'sub',
      'unique_name',
    ]);

    final resolvedName = fullName.trim().isNotEmpty
        ? fullName.trim()
        : _firstNonEmpty(claims, const ['fullName', 'name', 'given_name']);

    final resolvedRole = _firstNonEmpty(claims, const ['role', 'roles']);

    final currentUser = <String, dynamic>{
      'access_token': token,
      'token_type': 'bearer',
      'expires_in': remainingSec,
      'refresh_token': '',
      'userName': resolvedUser,
      'id': resolvedId.isNotEmpty ? resolvedId : resolvedUser,
      'logtime': issuedUtc.toIso8601String(),
      'code': '200',
      'result': 'true',
      'passtype': '',
      'name': resolvedName.isNotEmpty ? resolvedName : resolvedUser,
      'principal': resolvedUser,
      'idpc': '',
      'roles': resolvedRole.isNotEmpty ? resolvedRole : 'SINHVIEN',
      'wcf': '',
      '.issued': issuedUtc.toIso8601String(),
      '.expires': expiryUtc.toIso8601String(),
      'expires_timestamp': expiryUtc.millisecondsSinceEpoch,
      'fullName': resolvedName.isNotEmpty ? resolvedName : resolvedUser,
      'expires_time': expiryUtc.toIso8601String(),
    };

    return <String, String>{
      'CURRENT_USER': jsonEncode(currentUser),
      'lang': 'vi',
      if (schoolCode.trim().isNotEmpty) 'matruong': schoolCode.trim(),
    };
  }

  /// Giữ lại để không gãy nơi gọi cũ.
  static Map<String, String> buildLocalStorage({
    required String accessToken,
    String studentId = '',
    String fullName = '',
    String schoolCode = 'CNTN',
  }) =>
      buildSessionStorage(
        accessToken: accessToken,
        studentId: studentId,
        fullName: fullName,
        schoolCode: schoolCode,
      );

  static Map<String, dynamic> _decodeJwtPayload(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return const {};
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final map = jsonDecode(decoded);
      if (map is Map) {
        return map.map((k, v) => MapEntry('$k', v));
      }
    } catch (_) {}
    return const {};
  }

  static String _firstNonEmpty(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      if (v is List && v.isNotEmpty) {
        final joined =
            v.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).join(',');
        if (joined.isNotEmpty) return joined;
      }
    }
    return '';
  }
}
