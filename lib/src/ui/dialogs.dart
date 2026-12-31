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
    final strings = AppStrings.resolve(widget.controller.settings.language);
    return AlertDialog(
      icon: const Icon(Icons.person_add_outlined),
      title: Text(strings.addOfflineAccountTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.addOfflineAccountBody),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: strings.playerNameLabel,
                helperText: strings.playerNameHelper,
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(strings.addAndSetActive),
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
    final strings = AppStrings.resolve(widget.controller.settings.language);
    return AlertDialog(
      icon: const BrandIconTile(brand: 'java', size: 48, iconSize: 28),
      title: Text(strings.manualJavaTitle),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.manualJavaBody),
            const SizedBox(height: 16),
            TextField(
              controller: _path,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: strings.javaPathLabel,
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
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(strings.applyButton),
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
    final strings = AppStrings.resolve(widget.controller.settings.language);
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
      title: Text(strings.chooseVersionTitle),
      content: SizedBox(
        width: 620,
        height: 560,
        child: Column(
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: strings.searchVersionsHint,
                prefixIcon: const Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(strings.filterAll),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: Text(strings.filterReleases),
                  selected: _filter == 'release',
                  onSelected: (_) => setState(() => _filter = 'release'),
                ),
                ChoiceChip(
                  label: Text(strings.filterSnapshots),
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
                            ? strings.versionListLoading
                            : strings.noMatchingVersions,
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
                                ? strings.instanceReleaseLabel
                                : version.type == 'snapshot'
                                ? strings.instanceSnapshotLabel
                                : version.type} · ${formatDate(version.releaseTime, chinese: strings.isZh)}',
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
          child: Text(strings.cancel),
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
        AppStrings.resolve(controller.settings.language).installedSuccess,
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
      showAppSnackBar(
        context,
        AppStrings.resolve(controller.settings.language).gameStarted,
      );
    }
  } on LauncherException catch (error) {
    if (error.code == 'no_account' && context.mounted) {
      final added = await showOfflineAccountDialog(context, controller);
      if (added && context.mounted) {
        try {
          await launch();
          if (context.mounted) {
            showAppSnackBar(
              context,
              AppStrings.resolve(controller.settings.language).gameStarted,
            );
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

  AppStrings get _strings =>
      AppStrings.resolve(widget.controller.settings.language);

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
        throw LauncherException(_strings.microsoftClientIdRequired);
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
        _status = code.message.isNotEmpty
            ? code.message
            : _strings.microsoftDeviceStatus;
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
      showAppSnackBar(context, _strings.microsoftCodeCopied);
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
        _strings.microsoftBrowserOpenFailed,
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = _strings;
    final code = _code;
    return AlertDialog(
      icon: const BrandIconTile(brand: 'microsoft', size: 48, iconSize: 26),
      title: Text(strings.microsoftLoginTitle),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (code == null) ...[
                Text(strings.microsoftDeviceIntro),
                const SizedBox(height: 16),
                TextField(
                  controller: _clientId,
                  key: const ValueKey('microsoft-client-id-field'),
                  onSubmitted: (_) => _begin(),
                  decoration: InputDecoration(
                    labelText: strings.microsoftClientIdOptionalLabel,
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
                  strings.microsoftOpenPageIntro,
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
                      label: Text(strings.microsoftOpenBrowserAction),
                    ),
                    OutlinedButton.icon(
                      onPressed: _copyCode,
                      icon: const Icon(Icons.copy, size: 18),
                      label: Text(strings.microsoftCopyCodeAction),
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
          child: Text(strings.cancel),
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
                : Text(strings.microsoftGetCodeAction),
          )
        else if (!_waiting && _error != null)
          FilledButton(onPressed: _begin, child: Text(strings.retry)),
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
    final strings = AppStrings.resolve(widget.controller.settings.language);
    return AlertDialog(
      icon: const Icon(Icons.public),
      title: Text(strings.skinSiteLoginTitle),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.skinSiteIntro),
              const SizedBox(height: 16),
              TextField(
                controller: _apiRoot,
                decoration: InputDecoration(
                  labelText: strings.skinSiteApiRootLabel,
                  hintText: 'https://littleskin.cn/api/yggdrasil',
                  prefixIcon: const Icon(Icons.link),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _username,
                decoration: InputDecoration(
                  labelText: strings.skinSiteUsernameLabel,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: strings.skinSitePasswordLabel,
                  prefixIcon: const Icon(Icons.lock_outline),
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
          child: Text(strings.cancel),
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
              : Text(strings.skinSiteSubmit),
        ),
      ],
    );
  }
}

Future<void> showMicrosoftClientIdDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _MicrosoftClientIdDialog(controller: controller),
  );
  if (saved == true && context.mounted) {
    showAppSnackBar(
      context,
      AppStrings.resolve(controller.settings.language)
          .microsoftClientSettingsSaved,
    );
  }
}

class _MicrosoftClientIdDialog extends StatefulWidget {
  const _MicrosoftClientIdDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_MicrosoftClientIdDialog> createState() =>
      _MicrosoftClientIdDialogState();
}

class _MicrosoftClientIdDialogState extends State<_MicrosoftClientIdDialog> {
  late final TextEditingController _id;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _id = TextEditingController(
      text: widget.controller.settings.microsoftClientId ?? '',
    );
  }

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final value = _id.text.trim();
      await widget.controller.setMicrosoftClientId(
        value.isEmpty ? null : value,
      );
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
    final strings = AppStrings.resolve(widget.controller.settings.language);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      icon: const BrandIconTile(brand: 'microsoft', size: 44, iconSize: 24),
      title: Text(strings.microsoftClientSettingsTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.microsoftClientSettingsBody,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('microsoft-client-id-input'),
                controller: _id,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: strings.microsoftClientIdLabel,
                  hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                  helperText: strings.microsoftClientIdHint,
                  helperMaxLines: 3,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => openExternalUrl(
                    'https://portal.azure.com/#view/Microsoft_AAD_RegisteredApps/ApplicationsListBlade',
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(strings.openAzurePortal),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _error!,
                    style: text.bodyMedium?.copyWith(color: scheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(strings.save),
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
