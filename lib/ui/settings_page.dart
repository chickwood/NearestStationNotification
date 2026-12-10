import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../common.dart';
import '../l10n.dart';
import '../manager/settings_manager.dart';
import '../service/settings_save_service.dart';
import 'widgets/app_bar_action.dart';
import 'widgets/resetable_state.dart';

// ── Settings Page ─────────────────────────────────────────────────

class SettingsPage extends StatefulWidget {
  final SettingsManager settingsManager;
  final SettingsSaveService settingsSaveService;

  const SettingsPage(
    this.settingsManager,
    this.settingsSaveService, {
    super.key,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ResetableState<SettingsPage> {
  late SettingsManager _draft;
  late SettingsManager _baseline;
  bool _dialogOpen = false;

  bool get _isDirty => !_draft.sameAs(_baseline);
  bool get _busy => widget.settingsSaveService.busy.value;

  @override
  void initState() {
    super.initState();

    // ページ内操作的临时副本，离开则丢弃
    _draft = widget.settingsManager.copyWith();
    if (!_draft.historyEnabled) {
      _draft = _draft.copyWith(historyMergeView: false);
    }
    // 正規化後の値を基準にする（入場直後に「変更あり」と誤判定しない）
    _baseline = _draft;
    widget.settingsSaveService.last.addListener(_handleLastChanged);
    widget.settingsSaveService.busy.addListener(_handleBusyChanged);
  }

  @override
  void dispose() {
    widget.settingsSaveService.last.removeListener(_handleLastChanged);
    widget.settingsSaveService.busy.removeListener(_handleBusyChanged);
    super.dispose();
  }

  void _handleLastChanged() => resetState();
  void _handleBusyChanged() => resetState();

  Future<void> _save() async {
    if (await widget.settingsSaveService.save(_draft) && mounted) {
      setState(() => _baseline = _draft);
    }
  }

  /// 唯一の退出経路。未保存の変更がある場合のみ確認する。
  Future<void> _requestExit() async {
    if (!_isDirty || _busy) {
      Navigator.of(context).pop();
      return;
    }
    if (_dialogOpen) return; // 連打・二重表示の防止
    _dialogOpen = true;

    try {
      final l10n = L10n.of(context);
      final ml10n = MaterialLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          actionsPadding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 8.0),
          content: Text(l10n.settingsDiscardConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(ml10n.cancelButtonLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(ml10n.okButtonLabel),
            ),
          ],
        ),
      );

      if (!mounted) return;
      if (discard == true) Navigator.of(context).pop();
    } finally {
      _dialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final busy = _busy;

    return PopScope<Object?>(
      canPop: !_isDirty || _busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_requestExit());
      },
      child: Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          title: Text(l10n.settingsPageTitle),
          actions: [
            AppBarAction(
              onPressed: busy || !_isDirty ? null : _save,
              icon: const Icon(Icons.save),
              tooltip: l10n.settingsSave,
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── 検出駅数 ────────────────────────────────────────────
                Text(
                  l10n.settingsStationCount,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                _SegmentedRow<StationCount>(
                  values: const [StationCount.game, StationCount.max],
                  selected: _draft.stationCount,
                  labelOf: (v) => v.label,
                  onChanged: (v) =>
                      setState(() => _draft = _draft.copyWith(stationCount: v)),
                ),
                const SizedBox(height: 12),
                // ── 位置情報取得頻度 ────────────────────────────────────
                Text(
                  l10n.settingsLocationInterval,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                _SegmentedRow<LocationInterval>(
                  values: LocationInterval.values,
                  selected: _draft.locationInterval,
                  labelOf: (v) => l10n.settingsLocationIntervalLabel(v.seconds),
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(locationInterval: v),
                  ),
                ),
                const SizedBox(height: 12),
                // ── 历史记录开关 ────────────────────────────────────
                Text(
                  l10n.settingsHistory,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                _SwitchRow(
                  label: l10n.settingsHistoryEnabled,
                  value: _draft.historyEnabled,
                  onChanged: (v) => setState(() {
                    _draft = _draft.copyWith(
                      historyEnabled: v,
                      historyMergeView: v ? _draft.historyMergeView : false,
                    );
                  }),
                ),
                const SizedBox(height: 4),
                _SwitchRow(
                  label: l10n.settingsHistoryMergeView,
                  value: _draft.historyEnabled && _draft.historyMergeView,
                  onChanged: (v) => setState(() {
                    _draft = _draft.copyWith(historyMergeView: v);
                  }),
                  enabled: _draft.historyEnabled,
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCECFF),
                      border: Border.all(color: const Color(0xFF4080FF)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.info, color: Color(0xFF4080FF)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l10n.settingsNotice,
                            style: TextStyle(
                              color: Colors.grey.shade800,
                              fontSize: 12.0,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Segmented row（汎用）─────────────────────────────────────────

class _SegmentedRow<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  const _SegmentedRow({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: values.map((v) {
          final isSelected = v == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(v),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF4080FF)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  labelOf(v),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey.shade800,
                    fontSize: 12.0,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final active = enabled && value;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? () => onChanged(!value) : null,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: enabled ? Colors.grey.shade800 : Colors.grey,
                  fontSize: 12.0,
                ),
              ),
            ),
            SizedBox(
              height: 20.0,
              child: Transform.scale(
                scale: 0.75,
                alignment: Alignment.centerRight,
                child: Switch(
                  value: active,
                  activeTrackColor: const Color(0xFF4080FF),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: enabled ? onChanged : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
