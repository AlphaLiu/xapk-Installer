/// Final outcome of an install session handed back by the platform.
class InstallResult {
  const InstallResult({
    required this.succeeded,
    required this.status,
    required this.message,
  });

  final bool succeeded;

  /// Raw platform status, used for the diagnostic code shown to the user.
  final String status;

  final String message;
}
