import 'dart:async';

import 'package:flutter_styled_toast/flutter_styled_toast.dart';
import 'package:material_ui/material_ui.dart';

import '../common.dart';
import '../coordinator.dart';
import '../l10n.dart';
import '../manager/event_manager.dart';
import '../manager/history_manager.dart';
import '../manager/settings_manager.dart';
import '../manager/station_manager.dart';
import '../service/history_archive_service.dart';
import '../service/history_backup_service.dart';
import '../service/info_import_service.dart';
import '../service/settings_save_service.dart';
import 'history_page.dart';
import 'info_page.dart';
import 'settings_page.dart';
import 'station_compass_page.dart';
import 'station_list_page.dart';
import 'widgets/app_bar_action.dart';
import 'widgets/app_bar_menu.dart';
import 'widgets/background_task_widget.dart';
import 'widgets/resetable_state.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ResetableState<HomePage>
    with WidgetsBindingObserver {
  SettingsManager? _settingsManager;
  StationManager? _stationManager;
  EventManager? _eventManager;
  HistoryManager? _historyManager;

  Coordinator? _coordinator;

  late final InfoImportService _infoImportService;
  late final SettingsSaveService _settingsSaveService;
  late final HistoryBackupService _historyBackupService;
  late final HistoryArchiveService _historyArchiveService;

  int _viewIndex = 0; // 0: 列表页, 1: 罗盘页（纯内存状态）

  @override
  void initState() {
    super.initState();

    _infoImportService = InfoImportService();
    _settingsSaveService = SettingsSaveService();
    _historyBackupService = HistoryBackupService();
    _historyArchiveService = HistoryArchiveService();
    _infoImportService.last.addListener(_handleInfoImportResultNotified);
    _settingsSaveService.last.addListener(_handleSettingsSaveResultNotified);
    _historyBackupService.last.addListener(_handleHistoryBackupResultNotified);
    _historyArchiveService.last.addListener(
      _handleHistoryArchiveResultNotified,
    );
    _historyArchiveService.busy.addListener(_handleHistoryArchiveChanged);
    _historyArchiveService.progress.addListener(_handleHistoryArchiveChanged);

    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _infoImportService.last.removeListener(_handleInfoImportResultNotified);
    _settingsSaveService.last.removeListener(_handleSettingsSaveResultNotified);
    _historyBackupService.last.removeListener(
      _handleHistoryBackupResultNotified,
    );
    _historyArchiveService.last.removeListener(
      _handleHistoryArchiveResultNotified,
    );
    _historyArchiveService.busy.removeListener(_handleHistoryArchiveChanged);
    _historyArchiveService.progress.removeListener(
      _handleHistoryArchiveChanged,
    );
    _historyArchiveService.cancel();
    _infoImportService.dispose();
    _settingsSaveService.dispose();
    _historyBackupService.dispose();
    _historyArchiveService.dispose();

    _coordinator?.removeLocationResultHandler(_handleLocationResultReceived);
    _coordinator?.removeRunningStatusHandler(_handleRunningStatusChanged);
    _coordinator?.stop();

    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // inactive などの過渡状態は無視し、paused / resumed のみ伝達する
    switch (state) {
      case AppLifecycleState.paused:
        _coordinator?.changeActive(false);
      case AppLifecycleState.resumed:
        _coordinator?.changeActive(true);
      default:
        break;
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    super.didChangeLocales(locales);

    // 厳格な locale 解析（MaterialApp と同一の L10n.resolve を使用）
    _coordinator?.changeLocale(L10n(L10n.resolve(locales)));
  }

  @override
  Widget build(BuildContext context) {
    if (_coordinator == null ||
        _settingsManager == null ||
        _stationManager == null ||
        _eventManager == null ||
        _historyManager == null) {
      return const Scaffold();
    }

    final l10n = L10n.of(context);
    return BackgroundTaskWidget(
      channelId: Common.bgtChannelId,
      canPop: _coordinator!.runningStatus == RunningStatus.stopped,
      child: Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          titleSpacing: 16,
          // title: Row(
          //   children: [
          //     // Image.asset(
          //     //   'assets/ic_title.png',
          //     //   color: Colors.white,
          //     //   width: 32,
          //     //   height: 32,
          //     //   fit: BoxFit.contain,
          //     // ),
          //     // const SizedBox(width: 4),
          //     Flexible(child: Text(l10n.appTitle)),
          //   ],
          // ),
          title: Text(l10n.appTitle),
          actions: [
            // 列表 / 罗盘视图切换
            if (_coordinator!.runningStatus == RunningStatus.running)
              AppBarAction(
                onPressed: _switchView,
                icon: _viewIndex == 0
                    ? const Icon(Icons.near_me)
                    : const Icon(Icons.view_list),
              ),
            // 开始/停止
            AppBarAction(
              onPressed: _handlePlay,
              icon: _coordinator!.runningStatus == RunningStatus.running
                  ? const Icon(Icons.stop)
                  : const Icon(Icons.play_arrow),
              color: _coordinator!.runningStatus == RunningStatus.starting
                  ? const Color(0xFFA0C0FF)
                  : Colors.white,
            ),
            // 设置 / 信息菜单（starting 中・アーカイブ中は無効化）
            AppBarMenu<HomeMenuAction>(
              enabled:
                  !_historyArchiveService.busy.value &&
                  _coordinator!.runningStatus != RunningStatus.starting,
              position: PopupMenuPosition.under,
              icon: const Icon(Icons.more_vert),
              iconColor:
                  _historyArchiveService.busy.value ||
                      _coordinator!.runningStatus == RunningStatus.starting
                  ? const Color(0xFFA0C0FF)
                  : Colors.white,
              onSelected: (action) {
                switch (action) {
                  case HomeMenuAction.settings:
                    _showSettingsPage();
                    break;
                  case HomeMenuAction.history:
                    if (_settingsManager!.historyEnabled) {
                      _showHistoryPage();
                    }
                    break;
                  case HomeMenuAction.info:
                    _showInfoPage();
                    break;
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: HomeMenuAction.settings,
                  child: Text(l10n.settingsPageTitle),
                ),
                PopupMenuItem(
                  value: HomeMenuAction.history,
                  enabled: _settingsManager!.historyEnabled,
                  child: Text(
                    l10n.historyTitle,
                    style: _settingsManager!.historyEnabled
                        ? null
                        : const TextStyle(color: Colors.grey),
                  ),
                ),
                PopupMenuItem(
                  value: HomeMenuAction.info,
                  child: Text(l10n.infoPageTitle),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            if (_historyArchiveService.busy.value)
              LinearProgressIndicator(
                value: _historyArchiveService.progress.value > 0
                    ? _historyArchiveService.progress.value
                    : null,
                color: const Color(0xFF4080FF),
                backgroundColor: const Color(0xFFDCECFF),
              ),
            Expanded(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: IndexedStack(
                    index: _viewIndex,
                    children: [
                      StationListPage(
                        stationResults: _coordinator!.stationResults,
                        runningStatus: _coordinator!.runningStatus,
                        stationManager: _stationManager!,
                        stationCount: _settingsManager!.stationCount,
                        archiving: _historyArchiveService.busy.value,
                      ),
                      StationCompassPage(
                        positionResult: _coordinator!.positionResult,
                        stationResults:
                            _coordinator!.stationResults ??
                            const <StationResult>[],
                        runningStatus: _coordinator!.runningStatus,
                        settingsManager: _settingsManager!,
                        onHeadingUpChanged: _changeCompassHeadingUp,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 初期化 ──────────────────────────────────────────────────────

  /// アプリ起動時に呼び出初期化処理
  Future<void> _initialize() async {
    final l10n = L10n.of(context);
    final active = true; // 应用启动时 active 必然为 true

    try {
      late SettingsManager settingsManager;
      late StationManager stationManager;
      late EventManager eventManager;
      late HistoryManager historyManager;
      await Future.wait([
        SettingsManager.load().then((value) => settingsManager = value),
        StationManager.load().then((value) => stationManager = value),
        EventManager.load().then((value) => eventManager = value),
        HistoryManager.load().then((value) => historyManager = value),
      ]);

      final coordinator = Coordinator(
        l10n,
        active,
        settingsManager,
        stationManager,
        eventManager,
        historyManager,
      );
      _coordinator = coordinator;

      // UI handler 登録
      coordinator.addLocationResultHandler(
        _handleLocationResultReceived,
        active: true,
      );
      coordinator.addRunningStatusHandler(_handleRunningStatusChanged);

      await coordinator.init();

      if (!mounted) return;
      setState(() {
        _settingsManager = settingsManager;
        _stationManager = stationManager;
        _eventManager = eventManager;
        _historyManager = historyManager;
      });

      unawaited(_historyArchiveService.start(historyManager));
    } catch (e) {
      // 其他错误（文件读取失败等）
      debugPrint(e.toString());
      _showToast(l10n.errorMsg('$e'), isError: true);
    }
  }

  // ── ボタンイベント ────────────────────────────────────────────────

  /// アーカイブ中はキャンセルのみ、それ以外は開始 / 停止
  Future<void> _handlePlay() async {
    if (_historyArchiveService.busy.value) {
      _historyArchiveService.cancel();
      return;
    }

    if (_coordinator!.runningStatus == RunningStatus.stopped) {
      await _start();
    } else {
      await _stop();
    }
  }

  /// 起動ボタン押下時
  /// 権限リクエスト + 定位開始
  Future<void> _start() async {
    if (_settingsManager == null) return;

    setState(() => _viewIndex = 0);
    await _coordinator?.start();
    // 按钮外观变更
    // 在 service 内部由 init 绑定的 onRunningStatusChanged 触发
    // setState(() {
    //   _runningStatus = runningStatus;
    // });
  }

  Future<void> _stop() async {
    await _coordinator?.stop();
    // 按钮外观变更
    // 在 service 内部由 init 绑定的 onRunningStatusChanged 触发
    // setState(() {
    //   _runningStatus = runningStatus;
    // });
  }

  void _switchView() {
    setState(() => _viewIndex = _viewIndex == 0 ? 1 : 0);
  }

  /// 罗盘页朝向模式写回：保存结果由 _handleSettingsSaveResultNotified 统一处理
  void _changeCompassHeadingUp(bool headingUp) {
    if (_settingsManager!.compassHeadingUp == headingUp) return;
    unawaited(
      _settingsSaveService.save(
        _settingsManager!.copyWith(compassHeadingUp: headingUp),
      ),
    );
  }

  // ── Toast ──────────────────────────────────────────────────────

  void _showToast(String message, {bool isError = false}) {
    showToast(
      message,
      backgroundColor: isError
          ? const Color(0xFFFF4030) // Colors.red.shade700
          : const Color(0xFFDCECFF), // Colors.indigo.shade300
      textStyle: TextStyle(
        color: isError ? Colors.white : Colors.grey.shade800,
      ),
      textPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      textAlign: TextAlign.left,
      borderRadius: BorderRadius.circular(8),
    );
  }

  // ── Handler ──────────────────────────────────────────────

  void _handleLocationResultReceived(_, _) => resetState();
  void _handleRunningStatusChanged(_) => resetState();
  void _handleHistoryArchiveChanged() => resetState();

  // ── Service results ──────────────────────────────────────────────

  void _handleInfoImportResultNotified() {
    final result = _infoImportService.last.value;
    if (!mounted || result == null) return;

    final l10n = L10n.of(context);
    if (!result.succeeded) {
      _showToast(l10n.infoInvalidFile, isError: true);
      return;
    }

    final station = result.station;
    final event = result.event;

    if (station != null) {
      _coordinator?.changeStationData(station);
    }
    if (event != null) {
      _coordinator?.changeEventData(event);
    }
    setState(() {
      if (station != null) {
        _stationManager = station;
      }
      if (event != null) {
        _eventManager = event;
      }
    });

    if (station != null && event != null) {
      _showToast(l10n.infoImportedStationAndEvent);
    } else if (station != null) {
      _showToast(l10n.infoImportedStation);
    } else {
      _showToast(l10n.infoImportedEvent);
    }
  }

  void _handleSettingsSaveResultNotified() {
    final result = _settingsSaveService.last.value;
    if (!mounted || result == null) return;

    final l10n = L10n.of(context);
    if (!result.succeeded) {
      _showToast(l10n.settingsSaveFailed, isError: true);
      return;
    }

    final settings = result.settings!;
    setState(() {
      _settingsManager = settings;
    });
    // 无论运行状态如何都立即反映
    // （LocationProcessor 内部会根据 stream 状态自行判断）
    _coordinator?.changeSettings(settings);
    _showToast(l10n.settingsSaveSucceeded);
  }

  void _handleHistoryBackupResultNotified() {
    final result = _historyBackupService.last.value;
    if (!mounted || result == null || result.cancelled) return;

    final l10n = L10n.of(context);
    if (!result.succeeded) {
      _showToast(l10n.historyBackupFailed, isError: true);
      return;
    }

    if (result.action == HistoryBackupAction.export) {
      _showToast(l10n.historyExportSucceeded);
    } else {
      _showToast(l10n.historyImportSucceeded);
    }
  }

  void _handleHistoryArchiveResultNotified() {
    final result = _historyArchiveService.last.value;
    if (!mounted || result == null || result.cancelled) return;

    final l10n = L10n.of(context);
    if (!result.succeeded) {
      _showToast(l10n.historyArchiveFailed, isError: true);
      return;
    }

    _showToast(l10n.historyArchiveSucceeded);
  }

  // ── Settings Page ─────────────────────────────────────────────────────

  void _showSettingsPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(_settingsManager!, _settingsSaveService),
      ),
    );
  }

  // ── History Page ───────────────────────────────────────────────────

  void _showHistoryPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryPage(
          _coordinator!.historyConsumer,
          _historyManager!,
          _historyBackupService,
          _stationManager!,
          _settingsManager!,
          _settingsSaveService,
        ),
      ),
    );
  }

  // ── Info Page ───────────────────────────────────────────────────────

  void _showInfoPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InfoPage(
          _settingsManager!,
          _stationManager!,
          _eventManager!,
          _infoImportService,
        ),
      ),
    );
  }
}
