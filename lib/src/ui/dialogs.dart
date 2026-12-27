// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../error_text.dart';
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
      title: const Text('添加离线账户'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('只在本机生成离线 UUID，不连接 Mojang 验证服务器，适合单人游戏和离线测试。'),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: '玩家名',
                helperText: '3–16 位字母、数字或下划线',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('添加并设为当前'),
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
      title: const Text('手动指定 Java 路径'),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '可以填写 java 可执行文件、bin 目录或 Java 主目录。启动器只读取和运行检测，不会修改 Java。',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _path,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Java 路径',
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
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('应用'),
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
      title: const Text('选择 Minecraft 版本'),
      content: SizedBox(
        width: 620,
        height: 560,
        child: Column(
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: '搜索版本号',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('全部'),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: const Text('正式版'),
                  selected: _filter == 'release',
                  onSelected: (_) => setState(() => _filter = 'release'),
                ),
                ChoiceChip(
                  label: const Text('快照'),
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
                        all.isEmpty ? '版本列表还没有加载完成，请稍后再试。' : '没有匹配的版本',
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
                                ? '正式版'
                                : version.type == 'snapshot'
                                ? '快照'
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
          child: const Text('取消'),
        ),
      ],
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '确认',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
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
            child: const Text('取消'),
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
      showAppSnackBar(context, 'Minecraft 安装完成，可以启动游戏。');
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
      showAppSnackBar(context, '游戏已启动。');
    }
  } on LauncherException catch (error) {
    if (error.code == 'no_account' && context.mounted) {
      final added = await showOfflineAccountDialog(context, controller);
      if (added && context.mounted) {
        try {
          await launch();
          if (context.mounted) {
            showAppSnackBar(context, '游戏已启动。');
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
    if (_clientId.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
    }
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
        throw LauncherException('请输入 Microsoft 应用（公共客户端）ID。');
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
            : '请在浏览器中打开验证地址，并输入下面的一次性代码。';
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
      showAppSnackBar(context, '登录代码已复制。');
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
      showAppSnackBar(context, '无法自动打开浏览器，请手动打开上方地址。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final code = _code;
    return AlertDialog(
      icon: const BrandIconTile(brand: 'microsoft', size: 48, iconSize: 26),
      title: const Text('登录 Microsoft 账户'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (code == null) ...[
                const Text(
                  '使用 Microsoft OAuth 设备代码登录。需要先在 Azure 应用注册中创建应用（公共客户端），'
                  '开启“允许公共客户端流”，并把客户端 ID 填到下方。',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _clientId,
                  key: const ValueKey('microsoft-client-id-field'),
                  onSubmitted: (_) => _begin(),
                  decoration: const InputDecoration(
                    labelText: 'Azure 公共客户端 ID',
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
                  '在浏览器中打开以下页面，并输入一次性代码：',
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
                      label: const Text('打开浏览器'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _copyCode,
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('复制代码'),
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
          child: const Text('取消'),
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
                : const Text('继续并获取代码'),
          )
        else if (!_waiting && _error != null)
          FilledButton(onPressed: _begin, child: const Text('重试')),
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
      title: const Text('登录皮肤站账户'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '使用支持 Yggdrasil 协议的皮肤站账号。密码只用于本次登录请求，不会保存；'
                '令牌保存在系统安全凭据库中。启动时会按账户保存的 API 地址注入 authlib-injector。',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _apiRoot,
                decoration: const InputDecoration(
                  labelText: '皮肤站 API 根地址',
                  hintText: 'https://littleskin.cn/api/yggdrasil',
                  prefixIcon: Icon(Icons.link),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _username,
                decoration: const InputDecoration(
                  labelText: '用户名或邮箱',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: '密码',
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
          child: const Text('取消'),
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
              : const Text('登录皮肤站'),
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
