/// The permissions the installer depends on.
class PermissionStatus {
  const PermissionStatus({
    required this.installAllowed,
    required this.storageAllowed,
  });

  static const PermissionStatus none = PermissionStatus(
    installAllowed: false,
    storageAllowed: false,
  );

  /// "Install unknown apps" is granted, so Android will show its installer UI.
  final bool installAllowed;

  /// "All files access" is granted, so OBB data can be written.
  final bool storageAllowed;
}
