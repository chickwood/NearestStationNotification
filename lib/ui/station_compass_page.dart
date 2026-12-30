import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../common.dart';
import '../l10n.dart';
import '../manager/settings_manager.dart';
import 'widgets/segmented_row_widget.dart';

// ── Station Compass Page ──────────────────────────────────────────

class StationCompassPage extends StatelessWidget {
  final PositionResult? positionResult;
  final List<StationResult> stationResults;
  final RunningStatus runningStatus;
  final SettingsManager settingsManager;
  final ValueChanged<bool> onHeadingUpChanged;

  const StationCompassPage({
    super.key,
    required this.positionResult,
    required this.stationResults,
    required this.runningStatus,
    required this.settingsManager,
    required this.onHeadingUpChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final position = runningStatus == RunningStatus.running
        ? positionResult
        : null;
    final headingUp = settingsManager.compassHeadingUp;
    final headingValid =
        position != null && position.headingIndex != Direction.staying;
    final headingDegrees = headingValid ? position.heading : 0.0;
    final dialRotation = headingUp && headingValid ? -headingDegrees : 0.0;

    final stationCount = min(stationResults.length, Common.leastCount);
    final stations = List<_CompassStation>.generate(stationCount, (index) {
      final station = stationResults[index];
      return _CompassStation(
        label: station.name ?? '',
        distance: station.distanceInUnit,
        bearing: dialRotation + (station.bearing ?? 0.0),
        nearest: index == 0,
      );
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPositionResult(l10n, position),
        Text(
          l10n.settingsCompassHeading,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        SegmentedRowWidget<bool>(
          values: const [false, true],
          selected: headingUp,
          labelOf: (v) => v ? l10n.compassHeadingUp : l10n.compassNorthUp,
          onChanged: onHeadingUpChanged,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = min(
                  min(constraints.maxWidth, constraints.maxHeight),
                  480.0,
                );
                return SizedBox(
                  width: side,
                  height: side,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: Size.square(side),
                        painter: _CompassPainter(
                          dialRotation: dialRotation,
                          stations: stations,
                          labels: [
                            for (final direction in Direction.values.skip(1))
                              l10n.direction(direction),
                          ],
                        ),
                      ),
                      if (headingValid)
                        Transform.rotate(
                          angle: headingUp
                              ? 0
                              : Common.radians(headingDegrees, offset: -45),
                          child: const Icon(
                            Icons.near_me,
                            size: 64,
                            color: Color(0xFF4080FF),
                          ),
                        )
                      else
                        const Icon(
                          Icons.circle,
                          size: 20,
                          color: Color(0xFF4080FF),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  // ── Position result ────────────────────────────────────────────────

  Widget _buildPositionResult(L10n l10n, PositionResult? position) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.currentLocation,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        _PositionRow(
          labelL: l10n.latitude,
          valueL: position?.latitude.toStringAsFixed(6) ?? '--',
          labelR: l10n.longitude,
          valueR: position?.longitude.toStringAsFixed(6) ?? '--',
        ),
        const SizedBox(height: 4),
        _PositionRow(
          labelL: l10n.speed,
          valueL: position?.speedString ?? '--',
          labelR: l10n.accuracy,
          valueR: position?.accuracyString ?? '--',
        ),
        const SizedBox(height: 4),
        _PositionRow(
          labelL: l10n.heading,
          valueL: position == null
              ? '--'
              : l10n.direction(position.headingIndex),
          labelR: l10n.timestamp,
          valueR: position?.timeString ?? '--',
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _CompassPainter extends CustomPainter {
  final double dialRotation;
  final List<_CompassStation> stations;
  final List<String> labels;

  const _CompassPainter({
    required this.dialRotation,
    required this.stations,
    required this.labels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const accent = Color(0xFF4080FF);
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final dialRadius = radius * 0.64;
    final markerRadius = radius * 0.72;

    final dialPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..color = Colors.grey.shade300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(Common.radians(dialRotation));

    canvas.drawCircle(Offset.zero, dialRadius, dialPaint);
    canvas.drawCircle(Offset.zero, dialRadius, ringPaint);

    final tickPaint = Paint()
      ..color = Colors.grey.shade500
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final labelStyle = TextStyle(
      color: Colors.grey.shade800,
      fontSize: 13.0,
      fontWeight: FontWeight.bold,
    );
    final northStyle = TextStyle(
      color: accent,
      fontSize: 13.0,
      fontWeight: FontWeight.bold,
    );

    for (var i = 0; i < labels.length; i++) {
      final angle = Common.radians(45.0 * i, offset: 90.0);
      final dx = cos(angle);
      final dy = sin(angle);

      canvas.drawLine(
        Offset(dx * (dialRadius - 14), dy * (dialRadius - 14)),
        Offset(dx * (dialRadius - 4), dy * (dialRadius - 4)),
        tickPaint,
      );

      final painter = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: i == 0 ? northStyle : labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          dx * (dialRadius - 26) - painter.width / 2,
          dy * (dialRadius - 26) - painter.height / 2,
        ),
      );
    }

    canvas.restore();

    for (var i = 0; i < stations.length; i++) {
      final station = stations[i];
      final angle = Common.radians(station.bearing, offset: 90.0);
      final dx = cos(angle);
      final dy = sin(angle);
      final marker = Offset(dx * markerRadius, dy * markerRadius) + center;

      final fill = Paint()
        ..color = station.nearest ? accent : const Color(0xFFDCECFF);
      final border = Paint()
        ..color = station.nearest ? accent : const Color(0xFFA0C0FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(marker, 9, fill);
      canvas.drawCircle(marker, 9, border);

      final numberPainter = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color: station.nearest ? Colors.white : Colors.grey.shade800,
            fontSize: 10.0,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      numberPainter.paint(
        canvas,
        marker - Offset(numberPainter.width / 2, numberPainter.height / 2),
      );

      final maxWidth = max(
        dy.abs() > 0.5 ? radius * 1.0 : radius - (dx * markerRadius).abs() - 10,
        40.0,
      );
      final labelFill = Paint()
        ..color = station.nearest ? accent : const Color(0xFFA0C0FF)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      final namePainter = TextPainter(
        text: TextSpan(
          text: '${station.label} ${station.distance}',
          style: TextStyle(
            color: Colors.grey.shade800,
            fontSize: 10.0,
            fontWeight: station.nearest ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);

      final labelTop = switch (dy) {
        < -0.5 => marker.dy - 6 - namePainter.height,
        > 0.5 => marker.dy + 6,
        _ => marker.dy - namePainter.height / 2,
      };
      final labelLeft = switch (dx) {
        > 0.5 => marker.dx + 10,
        < -0.5 => marker.dx - 10 - namePainter.width,
        _ => marker.dx - namePainter.width / 2,
      };
      final labelRect = Rect.fromLTWH(
        labelLeft - 3,
        labelTop - 2,
        namePainter.width + 6,
        namePainter.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(4)),
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(4)),
        labelFill,
      );
      namePainter.paint(canvas, Offset(labelLeft, labelTop));
    }
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.dialRotation != dialRotation ||
      old.stations.length != stations.length ||
      old.labels.length != labels.length ||
      List.generate(
        labels.length,
        (i) => old.labels[i] != labels[i],
      ).any((v) => v) ||
      List.generate(
        stations.length,
        (i) =>
            old.stations[i].bearing != stations[i].bearing ||
            old.stations[i].label != stations[i].label,
      ).any((v) => v);
}

// ── Compass station ──────────────────────────────────────────────

class _CompassStation {
  final String label;
  final String distance;
  final double bearing;
  final bool nearest;

  const _CompassStation({
    required this.label,
    required this.distance,
    required this.bearing,
    required this.nearest,
  });
}

// ── Position row / cell ──────────────────────────────────────────

class _PositionCell extends StatelessWidget {
  final String label;
  final String value;

  const _PositionCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12.0),
            ),
            Text(
              value,
              style: TextStyle(
                color: Colors.grey.shade800,
                fontSize: 12.0,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PositionRow extends StatelessWidget {
  final String labelL;
  final String valueL;
  final String labelR;
  final String valueR;

  const _PositionRow({
    required this.labelL,
    required this.valueL,
    required this.labelR,
    required this.valueR,
  });

  @override
  Widget build(Object context) {
    return Row(
      children: [
        _PositionCell(label: labelL, value: valueL),
        const SizedBox(width: 8),
        _PositionCell(label: labelR, value: valueR),
      ],
    );
  }
}
