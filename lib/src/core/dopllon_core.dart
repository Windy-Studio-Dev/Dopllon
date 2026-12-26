// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import '../models/models.dart';

typedef _NativeStringCall = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _DartStringCall = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _NativeTwoStringCall = Pointer<Utf8> Function(
  Pointer<Utf8>,
  Pointer<Utf8>,
);
typedef _DartTwoStringCall = Pointer<Utf8> Function(
  Pointer<Utf8>,
  Pointer<Utf8>,
);
typedef _NativeNoArgCall = Pointer<Utf8> Function();
typedef _DartNoArgCall = Pointer<Utf8> Function();
typedef _NativeFreeCall = Void Function(Pointer<Utf8>);
typedef _DartFreeCall = void Function(Pointer<Utf8>);
typedef _NativeProcessAlive = Int32 Function(Int64);
typedef _DartProcessAlive = int Function(int);

/// Dart projection of the C++ core in `native/`.
///
/// All JSON parsing stays here so the rest of the app works with typed models.
/// Calls are synchronous by design: planning and argument construction are
/// pure, sub-100ms operations. Network and filesystem work stays asynchronous
/// in the service layer.
class DopllonCore {
  DopllonCore._(this._library) {
    _version = _library.lookupFunction<_NativeNoArgCall, _DartNoArgCall>(
      'dopllon_core_version',
    );
    _free = _library.lookupFunction<_NativeFreeCall, _DartFreeCall>(
      'dopllon_free',
    );
    _offlineAccountCall = _library
        .lookupFunction<_NativeStringCall, _DartStringCall>(
          'dopllon_offline_account',
        );
    _planMinecraftCall = _library
        .lookupFunction<_NativeTwoStringCall, _DartTwoStringCall>(
          'dopllon_plan_minecraft',
        );
    _buildLaunchCall = _library
        .lookupFunction<_NativeTwoStringCall, _DartTwoStringCall>(
          'dopllon_build_minecraft_launch',
        );
    _startProcessCall = _library
        .lookupFunction<_NativeStringCall, _DartStringCall>(
          'dopllon_start_process',
        );
    _processAliveCall = _library
        .lookupFunction<_NativeProcessAlive, _DartProcessAlive>(
          'dopllon_process_alive',
        );
    _publishNewFileCall = _library
        .lookupFunction<_NativeStringCall, _DartStringCall>(
          'dopllon_publish_new_file',
        );
  }

  static DopllonCore open() {
    final libraryOverride = Platform.environment['DOPLLON_CORE_LIBRARY']
        ?.trim();
    final libraryName = Platform.isWindows
        ? 'dopllon_core.dll'
        : Platform.isMacOS
        ? 'libdopllon_core.dylib'
        : 'libdopllon_core.so';
    final target = (libraryOverride != null && libraryOverride.isNotEmpty)
        ? libraryOverride
        : libraryName;
    try {
      return DopllonCore._(DynamicLibrary.open(target));
    } on ArgumentError catch (error) {
      throw LauncherException(
        '无法加载原生核心（$target）。请重新构建应用，确认动态库位于可执行文件旁。\n$error',
        code: 'core_load_failed',
      );
    }
  }

  final DynamicLibrary _library;
  late final _DartNoArgCall _version;
  late final _DartFreeCall _free;
  late final _DartStringCall _offlineAccountCall;
  late final _DartTwoStringCall _planMinecraftCall;
  late final _DartTwoStringCall _buildLaunchCall;
  late final _DartStringCall _startProcessCall;
  late final _DartProcessAlive _processAliveCall;
  late final _DartStringCall _publishNewFileCall;

  String get version {
    final pointer = _version();
    if (pointer == nullptr) {
      return 'unknown';
    }
    // The version pointer is static storage owned by the core. Do not free it.
    return pointer.toDartString();
  }

  OfflineIdentity offlineAccount(String username) {
    final result = _callOne(_offlineAccountCall, username);
    return OfflineIdentity.fromJson(_ensureOk(result));
  }

  MinecraftInstallPlan planMinecraft(
    Map<String, dynamic> versionJson, {
    required Map<String, dynamic> request,
  }) {
    final result = _callTwo(_planMinecraftCall, versionJson, request);
    return MinecraftInstallPlan.fromJson(_ensureOk(result));
  }

  LaunchArguments buildMinecraftLaunch(
    Map<String, dynamic> versionJson, {
    required Map<String, dynamic> request,
  }) {
    final result = _callTwo(_buildLaunchCall, versionJson, request);
    return LaunchArguments.fromJson(_ensureOk(result));
  }

  int startProcess({
    required String executable,
    required List<String> arguments,
    required String workingDirectory,
    required String logPath,
  }) {
    final result = _callOne(
      _startProcessCall,
      jsonEncode({
        'executable': executable,
        'arguments': arguments,
        'workingDirectory': workingDirectory,
        'logPath': logPath,
      }),
    );
    final pid = _ensureOk(result)['pid'];
    if (pid is int) {
      return pid;
    }
    if (pid is num) {
      return pid.toInt();
    }
    throw CoreCallException('原生核心没有返回有效的进程号', code: 'invalid_core_response');
  }

  bool isProcessAlive(int pid) {
    if (pid <= 0) {
      return false;
    }
    return _processAliveCall(pid) != 0;
  }

  void publishNewFile({required String source, required String destination}) {
    final result = _callOne(
      _publishNewFileCall,
      jsonEncode({'source': source, 'destination': destination}),
    );
    _ensureOk(result);
  }

  Map<String, dynamic> _callOne(_DartStringCall function, String text) {
    final pointer = text.toNativeUtf8(allocator: calloc);
    try {
      return _takeResult(function(pointer));
    } finally {
      calloc.free(pointer);
    }
  }

  Map<String, dynamic> _callTwo(
    _DartTwoStringCall function,
    Map<String, dynamic> versionJson,
    Map<String, dynamic> request,
  ) {
    final versionPointer = jsonEncode(versionJson)
        .toNativeUtf8(allocator: calloc);
    final requestPointer = jsonEncode(request).toNativeUtf8(allocator: calloc);
    try {
      return _takeResult(function(versionPointer, requestPointer));
    } finally {
      calloc.free(versionPointer);
      calloc.free(requestPointer);
    }
  }

  Map<String, dynamic> _takeResult(Pointer<Utf8> pointer) {
    if (pointer == nullptr) {
      throw CoreCallException('原生核心返回了空指针', code: 'null_core_result');
    }
    final String text;
    try {
      text = pointer.toDartString();
    } finally {
      _free(pointer);
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } on FormatException catch (error) {
      throw CoreCallException(
        '原生核心返回了无效 JSON：$error',
        code: 'invalid_core_response',
      );
    }
    throw CoreCallException('原生核心返回了非对象 JSON', code: 'invalid_core_response');
  }

  Map<String, dynamic> _ensureOk(Map<String, dynamic> result) {
    if (result['ok'] == true) {
      return result;
    }
    final error = result['error'];
    if (error is Map) {
      final code = error['code']?.toString();
      final message = error['message']?.toString();
      throw CoreCallException(
        message == null || message.isEmpty ? '原生核心操作失败' : message,
        code: code,
      );
    }
    throw CoreCallException('原生核心操作失败', code: 'unknown_core_error');
  }
}
