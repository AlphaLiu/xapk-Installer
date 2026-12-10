/// A file copied into the app inbox by the system file picker.
class PickedFile {
  const PickedFile({
    required this.name,
    required this.bytes,
    required this.path,
  });

  final String name;
  final int bytes;
  final String path;
}

/// Outcome of asking the user for a package file.
sealed class PickResult {
  const PickResult();
}

final class PickCancelled extends PickResult {
  const PickCancelled();
}

final class PickFailed extends PickResult {
  const PickFailed(this.message);

  final String message;
}

final class PickSucceeded extends PickResult {
  const PickSucceeded(this.file);

  final PickedFile file;
}
