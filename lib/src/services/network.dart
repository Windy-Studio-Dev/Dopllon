// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

const String kDopllonUserAgent =
    'Dopllon/0.1.0 (+https://github.com/Windy-Studio-Dev/Dopllon)';

/// Shared HTTP client: honours HTTP(S)_PROXY when present, caps connections,
/// and uses the same identified User-Agent for Mojang and Adoptium-free
/// endpoints (runtime provisioning is a later milestone).
http.Client createNetworkClient() {
  final ioClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 30)
    ..idleTimeout = const Duration(seconds: 20)
    ..maxConnectionsPerHost = 24
    ..userAgent = kDopllonUserAgent
    ..findProxy = HttpClient.findProxyFromEnvironment;
  return IOClient(ioClient);
}
