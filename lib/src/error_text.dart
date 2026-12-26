// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:io';

import 'models/models.dart';

/// Turn native/network/IO failures into a concise Chinese message. Keeping
/// this in one place makes error panels and snack bars consistent.
String describeError(Object error) {
  if (error is CoreCallException) {
    switch (error.code) {
      case 'unsupported_version':
        return '这个版本暂不受支持。当前首版支持直接安装的原版版本，'
            '继承式版本（如模组加载器）会在后续里程碑支持。';
      case 'unsafe_path':
        return '版本元数据包含不安全的文件路径，已拒绝操作。';
      case 'invalid_version':
      case 'invalid_json':
        return '版本元数据格式异常，已停止操作且没有改动任何文件。';
      case 'invalid_request':
      case 'invalid_account':
      case 'invalid_username':
        return error.message;
      case 'process_start_failed':
        return '无法启动游戏进程：${error.message}';
      case 'destination_exists':
        return '目标位置已存在文件，已停止且没有覆盖它。';
      case 'source_not_found':
        return '待发布的临时文件不存在，请重试。';
      case 'publish_failed':
        return '无法写入新文件：${error.message}';
    }
    return error.message;
  }
  if (error is LauncherException) {
    return error.message;
  }
  if (error is TimeoutException) {
    return '操作超时，请检查网络后重试。';
  }
  if (error is SocketException) {
    return '网络连接失败：${error.message}';
  }
  if (error is FileSystemException) {
    return '文件操作失败：${error.message}${error.osError == null ? '' : '（${error.osError!.message}）'}';
  }
  return '发生未预期的错误：$error';
}
