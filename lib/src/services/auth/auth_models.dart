// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

/// The credentials consumed by the Minecraft launcher for one session.
///
/// These values are short-lived and must never be persisted in the launcher's
/// account list. Microsoft and Yggdrasil refresh material lives in the
/// token vault instead.
class LaunchCredentials {
  const LaunchCredentials({
    this.accessToken = '',
    this.userType = 'msa',
    this.xuid = '',
    this.jvmArgs = const <String>[],
  });

  final String accessToken;
  final String userType;
  final String xuid;
  final List<String> jvmArgs;
}

/// The device-code challenge returned by Microsoft's OAuth 2.0 endpoint.
class MicrosoftDeviceCodeInfo {
  const MicrosoftDeviceCodeInfo({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUri,
    required this.expiresIn,
    this.interval = 5,
    this.message = '',
    this.verificationUriComplete,
  });

  factory MicrosoftDeviceCodeInfo.fromJson(Map<String, dynamic> json) {
    final deviceCode = _requiredString(json, 'device_code');
    final userCode = _requiredString(json, 'user_code');
    final verificationUri = _requiredString(json, 'verification_uri');
    final expiresIn = _positiveInt(json['expires_in']);
    if (expiresIn == null) {
      throw const FormatException('Microsoft 设备代码响应缺少有效的 expires_in');
    }

    final rawInterval = json['interval'];
    final interval = rawInterval == null ? 5 : _positiveInt(rawInterval);
    if (interval == null) {
      throw const FormatException('Microsoft 设备代码响应包含无效的 interval');
    }

    final rawComplete = json['verification_uri_complete'];
    final rawMessage = json['message'];
    return MicrosoftDeviceCodeInfo(
      deviceCode: deviceCode,
      userCode: userCode,
      verificationUri: verificationUri,
      expiresIn: expiresIn,
      interval: interval,
      message: rawMessage is String && rawMessage.trim().isNotEmpty
          ? rawMessage.trim()
          : '请在浏览器中打开 $verificationUri，并输入代码 $userCode 完成登录。',
      verificationUriComplete:
          rawComplete is String && rawComplete.trim().isNotEmpty
          ? rawComplete.trim()
          : null,
    );
  }

  final String deviceCode;
  final String userCode;
  final String verificationUri;

  /// Lifetime of the device code, in seconds.
  final int expiresIn;

  /// Minimum polling interval requested by the server, in seconds.
  final int interval;
  final String message;
  final String? verificationUriComplete;
}

/// Formats a 32-character, dashless Minecraft UUID in canonical hyphenated
/// form. The profile IDs returned by Minecraft and Yggdrasil are dashless.
String hyphenateUuid(String compact) {
  final value = _validatedCompactUuid(compact);
  return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
      '${value.substring(12, 16)}-${value.substring(16, 20)}-'
      '${value.substring(20)}';
}

/// Removes UUID hyphens, validates the hexadecimal value and returns it in
/// lower case.
String compactUuid(String dashed) {
  return _validatedCompactUuid(dashed.replaceAll('-', ''));
}

final RegExp _compactUuidPattern = RegExp(r'^[0-9a-fA-F]{32}$');

String _validatedCompactUuid(String input) {
  final value = input.trim();
  if (!_compactUuidPattern.hasMatch(value)) {
    throw const FormatException('Minecraft UUID 格式无效');
  }
  return value.toLowerCase();
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  throw FormatException('Microsoft 设备代码响应缺少 $key');
}

int? _positiveInt(Object? value) {
  int? parsed;
  if (value is num) {
    parsed = value.toInt();
  } else if (value is String) {
    parsed = int.tryParse(value.trim());
  }
  return parsed != null && parsed > 0 ? parsed : null;
}
