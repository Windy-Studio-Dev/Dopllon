// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:dopllon/src/services/auth/token_vault.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Windows Credential Manager vault round-trips, overwrites and deletes',
    () async {
      final vault = SecureTokenVault(keyPrefix: 'dopllon.test.vault.');
      final key = 'roundtrip-${DateTime.now().microsecondsSinceEpoch}';
      try {
        expect(await vault.read(key), isNull);
        await vault.write(key, '{"secret":"first"}');
        expect(await vault.read(key), '{"secret":"first"}');
        await vault.write(key, '{"secret":"second"}');
        expect(await vault.read(key), '{"secret":"second"}');
        await vault.delete(key);
        expect(await vault.read(key), isNull);
        // Deleting a missing credential is idempotent.
        await vault.delete(key);
      } finally {
        await vault.delete(key);
      }
    },
    skip: Platform.isWindows ? false : 'Windows Credential Manager test',
  );
}
