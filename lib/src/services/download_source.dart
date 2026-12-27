// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import '../models/models.dart';

/// URL routing for the selectable download sources.
///
/// Only well-known official hosts are rewritten. File integrity is still
/// enforced by the SHA-1 values in the version metadata, so switching mirrors
/// never bypasses verification.
extension DownloadSourceUrls on DownloadSource {
  String get manifestUrl => switch (this) {
    DownloadSource.official =>
      'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json',
    DownloadSource.bmclapi =>
      'https://bmclapi2.bangbang93.com/mc/game/version_manifest_v2.json',
  };

  String rewrite(String value) {
    if (this == DownloadSource.official) {
      return value;
    }
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return value;
    }
    final host = uri.host.toLowerCase();
    String path;
    if (host == 'libraries.minecraft.net') {
      path = '/maven${uri.path}';
    } else if (host == 'resources.download.minecraft.net') {
      path = '/assets${uri.path}';
    } else if (const {
      'piston-meta.mojang.com',
      'piston-data.mojang.com',
      'launchermeta.mojang.com',
      'launcher.mojang.com',
    }.contains(host)) {
      path = uri.path;
    } else {
      return value;
    }
    return Uri(
      scheme: 'https',
      host: 'bmclapi2.bangbang93.com',
      path: path,
      query: uri.hasQuery ? uri.query : null,
    ).toString();
  }
}
