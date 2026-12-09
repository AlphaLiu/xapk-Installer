import 'dart:async';

import 'package:flutter/services.dart';

import 'models.dart';

class XapkEngine {
  static const _control = MethodChannel('xapk/control');
  static const _events = EventChannel('xapk/events');

  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => Map<String, dynamic>.from(e as Map));

  Future<Map<String, dynamic>> deviceInfo() async =>
      Map<String, dynamic>.from(await _control.invokeMethod<Map>('deviceInfo') ?? {});

  Future<Map<String, dynamic>> permissions() async =>
      Map<String, dynamic>.from(await _control.invokeMethod<Map>('permissions') ?? {});

  Future<void> openInstallSettings() => _control.invokeMethod('openInstallSettings');
  Future<void> openStorageSettings() => _control.invokeMethod('openStorageSettings');

  /// 返回 {cancelled, name, bytes, path, error?}
  Future<Map<String, dynamic>> pick() async =>
      Map<String, dynamic>.from(await _control.invokeMethod<Map>('pick') ?? {});

  Future<String?> inboxName() => _control.invokeMethod<String>('inboxName');

  Future<void> clearInbox() => _control.invokeMethod('clearInbox');

  Future<Inspection> inspect() async {
    final m = await _control.invokeMethod<Map>('inspect') ?? const {};
    return Inspection.fromMap(m);
  }

  Future<void> install({required bool obbs}) =>
      _control.invokeMethod('install', {'obbs': obbs});

  Future<Map<String, dynamic>> writeObbs() async =>
      Map<String, dynamic>.from(await _control.invokeMethod<Map>('writeObbs') ?? {});

  Future<Map<String, dynamic>> installedInfo(String? pkg) async =>
      Map<String, dynamic>.from(
          await _control.invokeMethod<Map>('installedInfo', {'package': pkg}) ?? {});

  Future<bool> launch(String pkg) async =>
      await _control.invokeMethod<bool>('launch', {'package': pkg}) ?? false;

  Future<Map<String, dynamic>?> lastResult() async {
    final m = await _control.invokeMethod<Map>('lastResult');
    return m == null ? null : Map<String, dynamic>.from(m);
  }

  /// 重新拉起被系统拦截的「确认安装」弹窗；返回是否成功。
  Future<bool> retryConfirm() async =>
      await _control.invokeMethod<bool>('retryConfirm') ?? false;

  /// 是否有待确认的安装会话（弹窗被拦截过）。
  Future<bool> pendingConfirm() async =>
      await _control.invokeMethod<bool>('pendingConfirm') ?? false;

  /// 安装期间保持屏幕常亮，避免息屏导致系统会话被中止。
  Future<void> keepScreen(bool on) async =>
      _control.invokeMethod('keepScreen', {'on': on});
}
