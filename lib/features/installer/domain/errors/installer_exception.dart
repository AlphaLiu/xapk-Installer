/// Domain failure raised by the data layer.
///
/// The message is already suitable for the UI; presentation must not inspect
/// the raw platform exception that caused it.
class InstallerException implements Exception {
  const InstallerException(this.message);

  final String message;

  @override
  String toString() => message;
}
