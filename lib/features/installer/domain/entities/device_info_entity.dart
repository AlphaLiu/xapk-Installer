/// Android build facts shown under the app title.
class DeviceInfo {
  const DeviceInfo({this.release, this.sdk});

  final String? release;
  final int? sdk;

  bool get isKnown => release != null && sdk != null;
}
