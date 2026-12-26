// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../data/app_paths.dart';
import '../models/models.dart';

class _JavaCandidate {
  const _JavaCandidate(this.executablePath, this.source);

  final String executablePath;
  final String source;
}

/// Read-only Java discovery. It checks common installation locations and asks
/// each candidate for `-version`; it never downloads, edits, or installs Java.
class JavaDetector {
  JavaDetector(this.paths);

  final AppPaths paths;

  String get _javaExecutableName => Platform.isWindows ? 'java.exe' : 'java';

  static int majorFromVersion(String version) {
    final trimmed = version.trim();
    final legacy = RegExp(r'^1\.(\d+)').firstMatch(trimmed);
    if (legacy != null) {
      return int.tryParse(legacy.group(1)!) ?? 0;
    }
    final modern = RegExp(r'^(\d+)').firstMatch(trimmed);
    return modern == null ? 0 : int.tryParse(modern.group(1)!) ?? 0;
  }

  /// Detect every usable Java found in configured, managed, environment, PATH,
  /// and common system locations.
  Future<List<JavaRuntime>> detect({String? configuredPath}) async {
    final candidates = _collectCandidates(configuredPath);
    final seen = <String>{};
    final unique = <_JavaCandidate>[];
    for (final candidate in candidates) {
      final key = _normalizeKey(candidate.executablePath);
      if (seen.add(key)) {
        unique.add(candidate);
      }
    }
    final probed = await Future.wait(unique.map(_probe));
    return probed.whereType<JavaRuntime>().toList(growable: false);
  }

  /// Validate a user-supplied path. The path may be `java`, `java.exe`, a
  /// `bin` directory, or a Java home directory.
  Future<JavaRuntime?> probePath(String input, {String source = '手动指定'}) async {
    final executable = _resolveExecutable(input);
    if (executable == null) {
      return null;
    }
    return _probe(_JavaCandidate(executable, source));
  }

  String _normalizeKey(String path) {
    final absolute = p.normalize(p.absolute(path));
    return Platform.isWindows ? absolute.toLowerCase() : absolute;
  }

  List<_JavaCandidate> _collectCandidates(String? configuredPath) {
    final candidates = <_JavaCandidate>[];
    final environment = Platform.environment;

    void addExecutable(String? value, String source) {
      if (value == null || value.trim().isEmpty) {
        return;
      }
      final resolved = _resolveExecutable(value);
      if (resolved != null) {
        candidates.add(_JavaCandidate(resolved, source));
      }
    }

    void addDirect(String executable, String source) {
      candidates.add(_JavaCandidate(executable, source));
    }

    void considerHome(String homePath, String source) {
      addDirect(p.join(homePath, 'bin', _javaExecutableName), source);
      if (Platform.isMacOS) {
        addDirect(
          p.join(homePath, 'Contents', 'Home', 'bin', _javaExecutableName),
          source,
        );
      }
    }

    void scanHomes(String parent, String source, {int depth = 1}) {
      final root = Directory(parent);
      if (!root.existsSync()) {
        return;
      }
      List<FileSystemEntity> children;
      try {
        children = root.listSync(followLinks: false);
      } on FileSystemException {
        return;
      }
      for (final child in children) {
        if (child is! Directory) {
          continue;
        }
        considerHome(child.path, source);
        if (depth > 1) {
          List<FileSystemEntity> grandchildren;
          try {
            grandchildren = child.listSync(followLinks: false);
          } on FileSystemException {
            continue;
          }
          for (final grandchild in grandchildren) {
            if (grandchild is Directory) {
              considerHome(grandchild.path, source);
            }
          }
        }
      }
    }

    // 1. Explicit choice from the user.
    addExecutable(configuredPath, '手动指定');

    // 2. Runtimes we manage ourselves in the future (and manual ones placed
    //    under the launcher data directory today).
    considerHome(paths.runtimesDir.path, '启动器运行时');
    scanHomes(paths.runtimesDir.path, '启动器运行时', depth: 2);

    // 3. JAVA_HOME.
    addExecutable(environment['JAVA_HOME'], 'JAVA_HOME');

    // 4. PATH entries are directories containing java directly.
    final pathVariable =
        environment[Platform.isWindows ? 'Path' : 'PATH'] ??
        environment['PATH'] ??
        '';
    final separator = Platform.isWindows ? ';' : ':';
    for (final rawEntry in pathVariable.split(separator)) {
      var entry = rawEntry.trim();
      if (entry.length >= 2 && entry.startsWith('"') && entry.endsWith('"')) {
        entry = entry.substring(1, entry.length - 1);
      }
      if (entry.isEmpty) {
        continue;
      }
      addDirect(p.join(entry, _javaExecutableName), 'PATH');
    }

    // 5. Conventional vendor locations.
    if (Platform.isWindows) {
      final programFiles = environment['ProgramFiles'];
      final programFilesX86 = environment['ProgramFiles(x86)'];
      final localAppData = environment['LOCALAPPDATA'];
      if (programFiles != null) {
        for (final vendor in [
          'Java',
          'Eclipse Adoptium',
          'Microsoft',
          'Zulu',
          'BellSoft',
          'Amazon Corretto',
          'Semeru',
          'OpenJDK',
        ]) {
          scanHomes(p.join(programFiles, vendor), '系统目录');
        }
      }
      if (programFilesX86 != null) {
        scanHomes(p.join(programFilesX86, 'Java'), '系统目录');
      }
      if (localAppData != null) {
        for (final vendor in [
          p.join('Programs', 'Eclipse Adoptium'),
          p.join('Programs', 'Microsoft'),
          p.join('Programs', 'Java'),
        ]) {
          scanHomes(p.join(localAppData, vendor), '系统目录');
        }
      }
    } else if (Platform.isMacOS) {
      scanHomes('/Library/Java/JavaVirtualMachines', '系统目录', depth: 2);
      scanHomes('/System/Library/Java/JavaVirtualMachines', '系统目录', depth: 2);
      scanHomes('/opt/homebrew/opt', '系统目录');
      addExecutable('/usr/bin/java', '系统目录');
    } else {
      for (final root in [
        '/usr/lib/jvm',
        '/usr/java',
        '/opt/java',
        '/opt/jdk',
      ]) {
        scanHomes(root, '系统目录');
      }
      addExecutable('/usr/bin/java', '系统目录');
    }

    return candidates;
  }

  String? _resolveExecutable(String input) {
    var value = input.trim();
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      value = value.substring(1, value.length - 1).trim();
    }
    if (value.isEmpty) {
      return null;
    }
    value = p.normalize(p.absolute(value));
    final type = FileSystemEntity.typeSync(value);
    if (type == FileSystemEntityType.file) {
      final base = p.basename(value).toLowerCase();
      if (base == _javaExecutableName.toLowerCase() || base == 'java') {
        return value;
      }
      if (base == 'javaw.exe') {
        final sibling = p.join(p.dirname(value), 'java.exe');
        return File(sibling).existsSync() ? sibling : null;
      }
      return null;
    }
    if (type == FileSystemEntityType.directory) {
      final direct = p.join(value, _javaExecutableName);
      if (File(direct).existsSync()) {
        return direct;
      }
      final inBin = p.join(value, 'bin', _javaExecutableName);
      if (File(inBin).existsSync()) {
        return inBin;
      }
      if (Platform.isMacOS) {
        final contentsHome = p.join(
          value,
          'Contents',
          'Home',
          'bin',
          _javaExecutableName,
        );
        if (File(contentsHome).existsSync()) {
          return contentsHome;
        }
      }
    }
    return null;
  }

  Future<JavaRuntime?> _probe(_JavaCandidate candidate) async {
    final executable = candidate.executablePath;
    try {
      if (!await File(executable).exists()) {
        return null;
      }
      final result = await Process.run(
        executable,
        const ['-version'],
        runInShell: false,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      ).timeout(const Duration(seconds: 5));
      final output = '${result.stdout}\n${result.stderr}';
      final match = RegExp(r'version\s+"([^"]+)"').firstMatch(output);
      if (match == null) {
        return null;
      }
      final version = match.group(1)!;
      final major = majorFromVersion(version);
      if (major <= 0) {
        return null;
      }
      return JavaRuntime(
        executablePath: p.normalize(p.absolute(executable)),
        version: version,
        major: major,
        source: candidate.source,
      );
    } on ProcessException {
      return null;
    } on FileSystemException {
      return null;
    } on TimeoutException {
      return null;
    }
  }
}
