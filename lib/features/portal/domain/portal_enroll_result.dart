class PortalEnrollResult {
  final bool success;
  final String message;
  final String? code;
  final dynamic rawData;
  final bool requiresConfirmation;

  const PortalEnrollResult({
    required this.success,
    required this.message,
    this.code,
    this.rawData,
    this.requiresConfirmation = false,
  });
}
