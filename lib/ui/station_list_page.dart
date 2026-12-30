import 'package:material_ui/material_ui.dart';

import '../common.dart';
import '../l10n.dart';
import '../manager/station_manager.dart';
import 'widgets/overflow_scroll_hint_widget.dart';

// ── Station List Page ──────────────────────────────────────────────

class StationListPage extends StatefulWidget {
  final List<StationResult>? stationResults;
  final RunningStatus runningStatus;
  final StationManager stationManager;
  final StationCount stationCount;
  final bool archiving;

  const StationListPage({
    super.key,
    required this.stationResults,
    required this.runningStatus,
    required this.stationManager,
    required this.stationCount,
    required this.archiving,
  });

  @override
  State<StationListPage> createState() => _StationListPageState();
}

class _StationListPageState extends State<StationListPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    if (widget.archiving) {
      return Align(
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.historyArchiving,
              style: const TextStyle(color: Colors.grey),
            ),
            Text(
              l10n.historyArchivingForLongtime,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (widget.stationManager.count <= 0) {
      return Align(
        alignment: Alignment.topCenter,
        child: Text(
          l10n.countStations(0),
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }

    if (widget.runningStatus == RunningStatus.stopped) {
      return Align(
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.notStarted, style: const TextStyle(color: Colors.grey)),
            Text(l10n.tapToStart, style: const TextStyle(color: Colors.grey)),
            if (widget.stationManager.isSampleData) ...[
              const SizedBox(height: 4),
              Text(
                l10n.sampleInformationGuide,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ],
        ),
      );
    }

    if (widget.runningStatus == RunningStatus.starting) {
      return Align(
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.waitingForLocation,
              style: const TextStyle(color: Colors.grey),
            ),
            Text(
              l10n.waitingForLongtime,
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    final stationResults = widget.stationResults ?? const <StationResult>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.nearbyStations,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: OverflowScrollHintWidget(
              controller: _scrollController,
              repeatOnOverflow: true,
              child: ListView.separated(
                controller: _scrollController,
                itemCount: stationResults.length,
                itemBuilder: (_, index) {
                  final stationResult = stationResults[index];

                  return _StationTile(
                    index: index,
                    name: stationResult.name ?? '',
                    distance: stationResult.distanceInUnit,
                    direction: l10n.direction(stationResult.bearingIndex),
                    part: widget.stationCount.part(index),
                  );
                },
                separatorBuilder: (_, _) {
                  return const SizedBox(height: 4);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Station tile ─────────────────────────────────────────────────

class _StationTile extends StatelessWidget {
  final int index;
  final String name;
  final String distance;
  final String direction;
  final StationCountPart part;

  const _StationTile({
    required this.index,
    required this.name,
    required this.distance,
    required this.direction,
    required this.part,
  });

  // part → 配色（边框深一档 / 填充浅一档）
  static final _partBorderColors = <StationCountPart, Color>{
    StationCountPart.friend: Colors.grey.shade300,
    StationCountPart.event: const Color(0xFFB8D8FF),
    StationCountPart.radar: const Color(0xFFC0E8CC),
    StationCountPart.natsume: const Color(0xFFFFF0B0),
  };
  static final _partFillColors = <StationCountPart, Color>{
    StationCountPart.friend: Colors.grey.shade200,
    StationCountPart.event: const Color(0xFFDCECFF),
    StationCountPart.radar: const Color(0xFFE0F4E8),
    StationCountPart.natsume: const Color(0xFFFFF9E0),
  };

  @override
  Widget build(BuildContext context) {
    final isNearest = index == 0;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: isNearest ? 8 : 6,
      ),
      decoration: BoxDecoration(
        color: isNearest ? const Color(0xFFDCECFF) : Colors.white,
        border: Border.all(
          color: isNearest ? const Color(0xFF4080FF) : _partBorderColors[part]!,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: isNearest
                  ? const Color(0xFF4080FF)
                  : _partFillColors[part]!,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  color: isNearest ? Colors.white : Colors.grey.shade800,
                  fontSize: 12.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                color: Colors.grey.shade800,
                fontSize: 12.0,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Container(
            height: 20,
            width: 104,
            decoration: BoxDecoration(
              color: isNearest
                  ? const Color(0xFF4080FF)
                  : _partFillColors[part]!,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                '$direction $distance',
                style: TextStyle(
                  color: isNearest ? Colors.white : Colors.grey.shade800,
                  fontSize: 12.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
