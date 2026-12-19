part of 'main.dart';

extension UpdateActions on Screen {
  Future<void> checkUpdates({bool automatic = false}) async {
    if (locked || busy) return;
    if (!automatic) {
      manualUpdateRequested = true;
      tip('正在检查更新…');
    }
    if (checkingUpdate) return;
    final today = day(DateTime.now());
    if (automatic && settings['lastUpdateCheck'] == today) return;
    checkingUpdate = true;
    try {
      if (automatic) {
        await db.set('lastUpdateCheck', today);
        settings['lastUpdateCheck'] = today;
      }
      UpdateRelease? release;
      try {
        release = await updater.latest();
      } catch (_) {
        if (mounted && manualUpdateRequested && !locked) {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(
                content: const Text('检查失败，请检查网络后重试'),
                action: SnackBarAction(
                    label: '重试', onPressed: () => checkUpdates())));
        }
        return;
      }
      if (!mounted ||
          locked ||
          busy ||
          ModalRoute.of(context)?.isCurrent != true) return;
      if (manualUpdateRequested) ScaffoldMessenger.of(context).clearSnackBars();
      if (release == null) {
        if (manualUpdateRequested) tip('已是最新版本');
        return;
      }
      if (!manualUpdateRequested &&
          (settings['ignoredVersion'] == release.version ||
              input.text.isNotEmpty ||
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) return;
      final ignored = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => UpdateDialog(release!, this));
      if (ignored == true && mounted) {
        await db.set('ignoredVersion', release.version);
        settings['ignoredVersion'] = release.version;
      }
    } catch (_) {
      if (!automatic && mounted) tip('更新操作未完成');
    } finally {
      checkingUpdate = false;
      manualUpdateRequested = false;
    }
  }

  Future<void> checkAtStartup() async {
    if (!Platform.isAndroid || !mounted || locked) return;
    try {
      final folder = Directory('${dir.path}/updates');
      if (await folder.exists()) {
        final cutoff = DateTime.now().subtract(const Duration(days: 7));
        await for (final f in folder.list(followLinks: false)) {
          if (f is File && (await f.lastModified()).isBefore(cutoff))
            await f.delete();
        }
      }
    } on FileSystemException {
      /* Cache cleanup can wait until the next start. */
    }
    if (mounted) await checkUpdates(automatic: true);
  }
}

class UpdateDialog extends StatefulWidget {
  final UpdateRelease release;
  final Screen screen;
  const UpdateDialog(this.release, this.screen, {super.key});
  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  int percent = 0;
  bool working = false, permission = false;
  String message = '';
  bool stopped = false;
  void close([bool ignore = false]) {
    stopped = true;
    widget.screen.updater.cancel();
    Navigator.pop(context, ignore);
  }

  @override
  void dispose() {
    stopped = true;
    super.dispose();
  }

  Future<void> install() async {
    if (working) return;
    final r = widget.release, s = widget.screen;
    setState(() {
      working = true;
      message = '';
      percent = 0;
    });
    String failure = '下载失败，请检查网络或存储空间';
    try {
      await s.updater.download(r, s.dir, (value) {
        if (mounted && !stopped) setState(() => percent = value);
      });
      if (!mounted || stopped) return;
      failure = '本地备份失败，请检查存储空间';
      if (!s.locked) await s.snapshot();
      if (!mounted || stopped) return;
      if (s.locked ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        message = '请解锁后重新检查更新';
        return;
      }
      failure = '无法打开安装程序，请检查系统设置';
      final launched = await bridge.invokeMethod<bool>(
          'installUpdate', {'digest': r.digest, 'version': r.version});
      if (!mounted || stopped) return;
      if (launched == true) {
        close();
        return;
      }
      permission = true;
      message = '请允许安装来自记个账的应用，返回后继续安装';
    } on FormatException {
      message = '安装包校验失败，已停止安装';
    } on PlatformException catch (e) {
      message = e.code == 'invalid' ? '安装包校验失败，已停止安装' : failure;
    } catch (_) {
      message = failure;
    } finally {
      if (mounted && !stopped) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.release;
    return PopScope(
        canPop: !working,
        child: AlertDialog(
            shape: Compact.corners,
            scrollable: true,
            title: Text('发现新版本 ${r.version}', style: Compact.heading),
            content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (r.notes.isNotEmpty) Text(r.notes, style: Compact.body),
                  Compact.sectionGap,
                  Text(
                      '${(r.size / 1048576).toStringAsFixed(1)} MB · 安装前自动备份账单',
                      style: Compact.detail),
                  if (working) ...[
                    gap,
                    LinearProgressIndicator(
                        value: percent < 100 ? percent / 100 : null),
                    Compact.sectionGap,
                    Text(percent < 100 ? '正在下载 $percent%' : '正在校验并准备安装…',
                        style: Compact.detail)
                  ],
                  if (message.isNotEmpty) ...[
                    gap,
                    Text(message, style: Compact.body)
                  ]
                ]),
            actions: [
              if (!working && !permission)
                TextButton(
                    onPressed: () => close(true), child: const Text('忽略此版本')),
              TextButton(
                  onPressed: working && percent == 100 ? null : () => close(),
                  child: Text(working ? '取消' : '稍后')),
              if (!working)
                FilledButton(
                    onPressed: install,
                    child: Text(permission
                        ? '继续安装'
                        : message.isEmpty
                            ? '立即更新'
                            : '重试'))
            ]));
  }
}
