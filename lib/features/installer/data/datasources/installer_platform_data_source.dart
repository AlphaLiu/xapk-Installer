import 'dart:async';

import 'package:flutter/services.dart';

/// Thin wrapper over the native channels; it moves raw maps only and leaves
/// parsing to the repository.
class InstallerPlatformDataSource {
  static const MethodChannel _control = MethodChannel('xapk/control');
  static const EventChannel _events = EventChannel('xapk/events');

  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .where((Object? event) => event is Map)
      .map((Object? event) => Map<String, dynamic>.from(event! as Map));

  Future<Map<String, dynamic>> deviceInfo() => _invokeMap('deviceInfo');

  Future<Map<String, dynamic>> permissions() => _invokeMap('permissions');

  Future<void> openInstallSettings() =>
      _control.invokeMethod<void>('openInstallSettings');

  Future<void> openStorageSettings() =>
      _control.invokeMethod<void>('openStorageSettings');

  Future<Map<String, dynamic>> pick() => _invokeMap('pick');

  Future<Map<String, dynamic>> inspect() => _invokeMap('inspect');

  Future<void> install({required bool obbs}) =>
      _control.invokeMethod<void>('install', <String, dynamic>{'obbs': obbs});

  Future<Map<String, dynamic>> writeObbs() => _invokeMap('writeObbs');

  Future<bool> launch(String packageName) async =>
      await _control.invokeMethod<bool>(
        'launch',
        <String, dynamic>{'package': packageName},
      ) ??
      false;

  Future<Map<String, dynamic>?> lastResult() async {
    final result = await _control.invokeMethod<Map>('lastResult');
    return result == null ? null : Map<String, dynamic>.from(result);
  }

  Future<bool> retryConfirm() async =>
      await _control.invokeMethod<bool>('retryConfirm') ?? false;

  Future<void> keepScreen({required bool on}) =>
      _control.invokeMethod<void>('keepScreen', <String, dynamic>{'on': on});

  Future<Map<String, dynamic>> _invokeMap(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    final result = await _control.invokeMethod<Map>(method, arguments);
    return result == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(result);
  }
}
