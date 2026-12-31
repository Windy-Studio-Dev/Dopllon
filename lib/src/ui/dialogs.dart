// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../error_text.dart';
import '../l10n/app_strings.dart';
import '../services/auth/microsoft_loopback_auth.dart';
import '../models/models.dart';
import '../services/auth/auth_models.dart';
import '../state/launcher_controller.dart';
import 'widgets/common.dart';
import 'widgets/minecraft_visuals.dart';

Future<bool> showOfflineAccountDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _OfflineAccountDialog(controller: controller),
  );
  return result ?? false;
}

class _OfflineAccountDialog extends StatefulWidget {
  const _OfflineAccountDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_OfflineAccountDialog> createState() => _OfflineAccountDialogState();
}

class _OfflineAccountDialogState extends State<_OfflineAccountDialog> {
  final _name = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.addOfflineAccount(_name.text);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = describeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.person_add_outlined),
      title: const Text('Add offline account'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Generates an offline UUID locally without contacting Mojang. Great for singleplayer and offline testing.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Player name',
                helperText: '3–16 letters, digits or underscores',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Add and set active'),
        ),
      ],
    );
  }
}

Future<bool> showManualJavaDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _ManualJavaDialog(controller: controller),
  );
  return result ?? false;
}

class _ManualJavaDialog extends StatefulWidget {
  const _ManualJavaDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_ManualJavaDialog> createState() => _ManualJavaDialogState();
}

class _ManualJavaDialogState extends State<_ManualJavaDialog> {
  late final TextEditingController _path;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _path = TextEditingController(text: widget.controller.settings.javaPath);
  }

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.setJavaPath(_path.text);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = describeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const BrandIconTile(brand: 'java', size: 48, iconSize: 28),
      title: const Text('Specify Java path manually'),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter java.exe, a bin folder, or a Java home folder. The launcher only inspects and tests it; Java is never modified.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _path,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Java path',
                hintText:
                    r'C:\Program Files\Eclipse Adoptium\jre-25\bin\java.exe',
                errorText: _error,
                prefixIcon: const Icon(Icons.folder_open_outlined),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(
            AppStrings.resolve(widget.controller.settings.language).cancel,
          ),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Apply'),
        ),
      ],
    );
  }
}

Future<bool> chooseTargetVersion(
  BuildContext context,
  LauncherController controller,
) async {
  final selected = await showDialog<VersionSummary>(
    context: context,
    builder: (_) => _VersionPickerDialog(controller: controller),
  );
  if (selected == null) {
    return false;
  }
  try {
    await controller.selectTargetVersion(selected);
    return true;
  } catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
    return false;
  }
}

class _VersionPickerDialog extends StatefulWidget {
  const _VersionPickerDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_VersionPickerDialog> createState() => _VersionPickerDialogState();
}

class _VersionPickerDialogState extends State<_VersionPickerDialog> {
  final _search = TextEditingController();
  String _filter = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(VersionSummary version) {
    switch (_filter) {
      case 'release':
        return version.isRelease;
      case 'snapshot':
        return !version.isRelease && version.type.contains('snapshot');
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final all = widget.controller.versions;
    final query = _search.text.trim().toLowerCase();
    final versions = all
        .where((version) => _matches(version))
        .where(
          (version) =>
              query.isEmpty || version.id.toLowerCase().contains(query),
        )
        .toList(growable: false);
    final targetId = widget.controller.targetVersion?.id;
    return AlertDialog(
      icon: const Icon(Icons.layers_outlined),
      title: const Text('Choose Minecraft version'),
      content: SizedBox(
        width: 620,
        height: 560,
        child: Column(
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search versions',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: const Text('Releases'),
                  selected: _filter == 'release',
                  onSelected: (_) => setState(() => _filter = 'release'),
                ),
                ChoiceChip(
                  label: const Text('Snapshots'),
                  selected: _filter == 'snapshot',
                  onSelected: (_) => setState(() => _filter = 'snapshot'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: versions.isEmpty
                  ? Center(
                      child: Text(
                        all.isEmpty
                            ? 'The version list is still loading. Please try again shortly.'
                            : 'No matching versions',
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: versions.length,
                      itemBuilder: (context, index) {
                        final version = versions[index];
                        final selected = version.id == targetId;
                        return ListTile(
                          selected: selected,
                          leading: Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                          ),
                          title: Text(version.id),
                          subtitle: Text(
                            '${version.isRelease
                                ? 'Release'
                                : version.type == 'snapshot'
                                ? 'Snapshot'
                                : version.type} · ${formatDate(version.releaseTime)}',
                          ),
                          onTap: () => Navigator.of(context).pop(version),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            AppStrings.resolve(widget.controller.settings.language).cancel,
          ),
        ),
      ],
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      final cancelText = AppStrings.resolve(
        Localizations.maybeLocaleOf(context)?.languageCode == 'zh'
            ? AppLanguage.zh
            : AppLanguage.en,
      ).cancel;
      return AlertDialog(
        icon: Icon(
          destructive ? Icons.warning_amber_outlined : Icons.help_outline,
        ),
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Text(message),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelText),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

Future<void> installTargetWithFeedback(
  BuildContext context,
  LauncherController controller,
) async {
  try {
    await controller.installTarget();
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Minecraft installed. You can start playing now.',
      );
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
  }
}

Future<void> launchWithFeedback(
  BuildContext context,
  LauncherController controller, {
  String? versionId,
}) async {
  Future<void> launch() {
    return versionId == null
        ? controller.launchTarget()
        : controller.launchInstance(versionId);
  }

  try {
    await launch();
    if (context.mounted) {
      showAppSnackBar(context, 'Game started.');
    }
  } on LauncherException catch (error) {
    if (error.code == 'no_account' && context.mounted) {
      final added = await showOfflineAccountDialog(context, controller);
      if (added && context.mounted) {
        try {
          await launch();
          if (context.mounted) {
            showAppSnackBar(context, 'Game started.');
          }
        } catch (retryError) {
          if (context.mounted) {
            showAppSnackBar(context, describeError(retryError), error: true);
          }
        }
      }
      return;
    }
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
  }
}

Future<bool> showMicrosoftLoginDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final strings = AppStrings.resolve(controller.settings.language);
  // One-click browser flow is the default (HMCL / PCL2 style). Device code is
  // kept as an explicit fallback in Settings or when loopback cannot finish.
  if (controller.settings.loginMode == LoginMode.deviceCode) {
    return _showMicrosoftDeviceCode(context, controller);
  }
  try {
    await controller.signInMicrosoftWithBrowser(
      isCancelled: () => !context.mounted,
      onStatus: (_) {},
    );
    if (context.mounted) {
      showAppSnackBar(context, strings.microsoftSignedIn);
    }
    return true;
  } catch (error) {
    if (!context.mounted) {
      return false;
    }
    final message = describeError(error);
    // A missing or unreachable loopback endpoint usually means the browser
    // could not start; offer the device-code fallback the user can copy.
    final canFallback =
        error is LoopbackAuthTimeout ||
        error is LoopbackAuthRejected ||
        error is ArgumentError;
    if (!canFallback) {
      showAppSnackBar(context, message, error: true);
      return false;
    }
    showAppSnackBar(context, message, error: true);
    return _showMicrosoftDeviceCode(context, controller);
  }
}

Future<bool> _showMicrosoftDeviceCode(
  BuildContext context,
  LauncherController controller,
) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _MicrosoftLoginDialog(controller: controller),
  );
  return result ?? false;
}

class _MicrosoftLoginDialog extends StatefulWidget {
  const _MicrosoftLoginDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_MicrosoftLoginDialog> createState() => _MicrosoftLoginDialogState();
}

class _MicrosoftLoginDialogState extends State<_MicrosoftLoginDialog> {
  late final TextEditingController _clientId;
  MicrosoftDeviceCodeInfo? _code;
  String? _error;
  String _status = '';
  bool _starting = false;
  bool _waiting = false;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _clientId = TextEditingController(
      text: widget.controller.microsoftClientId,
    );
  }

  @override
  void dispose() {
    _cancelled = true;
    _clientId.dispose();
    super.dispose();
  }

  Future<void> _begin() async {
    if (_starting || _waiting) {
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
      _code = null;
    });
    try {
      final id = _clientId.text.trim();
      if (id.isEmpty) {
        throw LauncherException('Microsoft client ID is required.');
      }
      if (id != widget.controller.microsoftClientId) {
        await widget.controller.setMicrosoftClientId(id);
      }
      final code = await widget.controller.requestMicrosoftDeviceCode();
      if (!mounted) {
        return;
      }
      setState(() {
        _starting = false;
        _code = code;
        _waiting = true;
        _status = code.message.isNotEmpty ? code.message : 'Open the page in your browser and enter the one-time code below.';
      });
      _poll(code);
    } catch (error) {
      if (mounted) {
        setState(() {
          _starting = false;
          _error = describeError(error);
        });
      }
    }
  }

  Future<void> _poll(MicrosoftDeviceCodeInfo code) async {
    try {
      await widget.controller.completeMicrosoftLogin(
        code,
        isCancelled: () => _cancelled || !mounted,
        onStatus: (status) {
          if (mounted && !_cancelled) {
            setState(() {
              _status = status;
              _waiting = true;
            });
          }
        },
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted && !_cancelled) {
        setState(() {
          _waiting = false;
          _error = describeError(error);
        });
      } else if (mounted) {
        setState(() => _waiting = false);
      }
    }
  }

  Future<void> _copyCode() async {
    final code = _code?.userCode;
    if (code == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) {
      showAppSnackBar(context, 'Code copied.');
    }
  }

  Future<void> _openBrowser() async {
    final uri = _code?.verificationUri;
    if (uri == null) {
      return;
    }
    final parsed = Uri.tryParse(uri);
    if (parsed == null || !parsed.isScheme('https')) {
      return;
    }
    final opened = await openExternalUrl(parsed.toString());
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'Could not open the browser automatically. Open the address above manually.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final code = _code;
    return AlertDialog(
      icon: const BrandIconTile(brand: 'microsoft', size: 48, iconSize: 26),
      title: const Text('Sign in with Microsoft'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (code == null) ...[
                const Text(
                  'Device code flow: open the page below in any browser and enter the one-time code. '
                  'The built-in public client works by default; you only need your own Azure client ID if you want to override it.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _clientId,
                  key: const ValueKey('microsoft-client-id-field'),
                  onSubmitted: (_) => _begin(),
                  decoration: const InputDecoration(
                    labelText: 'Microsoft client ID (optional)',
                    hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: text.bodyMedium?.copyWith(color: scheme.error),
                  ),
                ],
              ] else ...[
                Text(
                  'Open the page below and enter this one-time code:',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurface),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  code.verificationUri,
                  style: text.bodyLarge?.copyWith(color: scheme.primary),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  code.userCode,
                  style: text.displaySmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _openBrowser,
                      icon: const Icon(Icons.open_in_browser, size: 18),
                      label: const Text('Open browser'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _copyCode,
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy code'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_waiting)
                  Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_status)),
                    ],
                  )
                else if (_status.isNotEmpty)
                  Text(_status),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: text.bodyMedium?.copyWith(color: scheme.error),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            _cancelled = true;
            Navigator.of(context).pop(false);
          },
          child: Text(
            AppStrings.resolve(widget.controller.settings.language).cancel,
          ),
        ),
        if (code == null)
          FilledButton(
            onPressed: _starting ? null : _begin,
            child: _starting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Get code'),
          )
        else if (!_waiting && _error != null)
          FilledButton(onPressed: _begin, child: const Text('Retry')),
      ],
    );
  }
}

Future<bool> showSkinSiteLoginDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SkinSiteLoginDialog(controller: controller),
  );
  return result ?? false;
}

class _SkinSiteLoginDialog extends StatefulWidget {
  const _SkinSiteLoginDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_SkinSiteLoginDialog> createState() => _SkinSiteLoginDialogState();
}

class _SkinSiteLoginDialogState extends State<_SkinSiteLoginDialog> {
  final _apiRoot = TextEditingController(
    text: 'https://littleskin.cn/api/yggdrasil',
  );
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _apiRoot.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.controller.signInYggdrasil(
        apiRoot: _apiRoot.text.trim(),
        username: _username.text.trim(),
        password: _password.text,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = describeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      icon: const Icon(Icons.public),
      title: const Text('Sign in to a skin site'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use a Yggdrasil-compatible skin site account. Your password is used only for this sign-in request and is never saved. '
                'Tokens are kept in the Windows Credential Manager and authlib-injector is applied at launch.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _apiRoot,
                decoration: const InputDecoration(
                  labelText: 'Skin site API root (HTTPS)',
                  hintText: 'https://littleskin.cn/api/yggdrasil',
                  prefixIcon: Icon(Icons.link),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _username,
                decoration: const InputDecoration(
                  labelText: 'Username or email',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: text.bodyMedium?.copyWith(color: scheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(false),
          child: Text(
            AppStrings.resolve(widget.controller.settings.language).cancel,
          ),
        ),
        FilledButton(
          key: const ValueKey('skin-site-submit'),
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Sign in'),
        ),
      ],
    );
  }
}

/// Opens a validated external https URL in the desktop's browser without
/// passing it through a shell. Returns false when no opener is available.
Future<bool> openExternalUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.isScheme('https') || uri.host.isEmpty) {
    return false;
  }
  try {
    if (Platform.isWindows) {
      await Process.start('rundll32', ['url.dll,FileProtocolHandler', url]);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.start('open', [url]);
      return true;
    }
    if (Platform.isLinux) {
      await Process.start('xdg-open', [url]);
      return true;
    }
  } catch (_) {
    // Caller shows a manual fallback message.
  }
  return false;
}
