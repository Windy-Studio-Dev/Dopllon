// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import '../../models/models.dart';

/// A small, explicitly separate store for authentication material.
///
/// Account records live in the normal launcher JSON store. Passwords, OAuth
/// codes, access tokens and refresh tokens belong here and nowhere else.
abstract class TokenVault {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// A [TokenVault] backed by Windows Credential Manager (`advapi32.dll`).
///
/// Auth services pass fully-qualified keys such as
/// `dopllon.auth.microsoft.<compactUuid>`. For convenience, keys that do not
/// already start with [keyPrefix] receive the prefix automatically.
///
/// The implementation calls `CredWriteW` / `CredReadW` / `CredDeleteW`
/// directly through `dart:ffi` (package:win32), so the Windows build does not
/// need the optional ATL component. Other desktop platforms do not implement
/// a native vault yet and fail explicitly instead of saving tokens in plaintext.
class SecureTokenVault implements TokenVault {
  const SecureTokenVault({this.keyPrefix = defaultKeyPrefix});

  static const String defaultKeyPrefix = 'dopllon.auth.';

  final String keyPrefix;

  String _key(String key) => key.startsWith(keyPrefix) ? key : '$keyPrefix$key';

  @override
  Future<String?> read(String key) async {
    _requireWindows();
    final target = _key(key);
    try {
      return _readCredential(target);
    } on LauncherException {
      rethrow;
    } catch (_) {
      throw LauncherException('无法读取系统安全存储中的登录凭据，请稍后重试', code: 'vault_error');
    }
  }

  @override
  Future<void> write(String key, String value) async {
    _requireWindows();
    final target = _key(key);
    try {
      _writeCredential(target, value);
    } on LauncherException {
      rethrow;
    } catch (_) {
      throw LauncherException('无法将登录凭据写入系统安全存储，请稍后重试', code: 'vault_error');
    }
  }

  @override
  Future<void> delete(String key) async {
    _requireWindows();
    final target = _key(key);
    try {
      using((arena) {
        final result = CredDelete(arena.pcwstr(target), CRED_TYPE_GENERIC);
        if (!result.value && result.error != ERROR_NOT_FOUND) {
          throw LauncherException(
            '无法清除系统安全存储中的登录凭据，请稍后重试',
            code: 'vault_error',
          );
        }
      });
    } on LauncherException {
      rethrow;
    } catch (_) {
      throw LauncherException('无法清除系统安全存储中的登录凭据，请稍后重试', code: 'vault_error');
    }
  }

  void _requireWindows() {
    if (!Platform.isWindows) {
      throw LauncherException(
        '当前平台尚未实现系统安全凭据库，无法保存或读取登录令牌',
        code: 'vault_unsupported',
      );
    }
  }

  String? _readCredential(String target) {
    return using((arena) {
      final credentialPointer = arena<Pointer<CREDENTIAL>>();
      final result = CredRead(
        arena.pcwstr(target),
        CRED_TYPE_GENERIC,
        credentialPointer,
      );
      if (!result.value) {
        if (result.error == ERROR_NOT_FOUND) {
          return null;
        }
        throw LauncherException('无法读取系统安全存储中的登录凭据，请稍后重试', code: 'vault_error');
      }
      try {
        final credential = credentialPointer.value.ref;
        final blob = credential.CredentialBlob.asTypedList(
          credential.CredentialBlobSize,
        );
        return utf8.decode(blob);
      } finally {
        if (!credentialPointer.value.isNull) {
          CredFree(credentialPointer.value);
        }
      }
    });
  }

  void _writeCredential(String target, String value) {
    using((arena) {
      final bytes = utf8.encode(value);
      final credential = arena<CREDENTIAL>();
      credential.ref
        ..Type = CRED_TYPE_GENERIC
        ..TargetName = arena.pwstr(target)
        ..UserName = arena.pwstr('Dopllon')
        ..Comment = arena.pwstr('Dopllon launcher login credential')
        ..Persist = CRED_PERSIST_LOCAL_MACHINE
        ..CredentialBlob = bytes.toNative(allocator: arena)
        ..CredentialBlobSize = bytes.length;
      final result = CredWrite(credential, 0);
      if (!result.value) {
        throw LauncherException('无法将登录凭据写入系统安全存储，请稍后重试', code: 'vault_error');
      }
    });
  }
}

/// An in-memory [TokenVault] for unit tests and other ephemeral use.
///
/// Keys are stored exactly as supplied. No platform channel or plugin is
/// touched, so this is safe to use under `flutter test` and plain Dart tests.
class MemoryTokenVault implements TokenVault {
  MemoryTokenVault([Map<String, String>? initialValues])
    : _values = <String, String>{...?initialValues};

  final Map<String, String> _values;

  /// A read-only snapshot of the stored key/value pairs.
  Map<String, String> get values => Map<String, String>.unmodifiable(_values);

  bool containsKey(String key) => _values.containsKey(key);

  void clear() => _values.clear();

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}
