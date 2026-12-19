// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

class SignalPainter extends CustomPainter {
  const SignalPainter(this.values, {required this.mode, required this.color});
  final List<double> values;
  final String mode;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Colors.white12
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(
        Offset(0, size.height * i / 4),
        Offset(size.width, size.height * i / 4),
        grid,
      );
    }
    if (mode == 'GAUGE') {
      _paintGauge(canvas, size);
      return;
    }
    if (values.isEmpty) return;
    if (mode == 'BAR') {
      final w = size.width / values.length;
      for (var i = 0; i < values.length; i++) {
        final h = values[i].clamp(0, 100) / 100 * size.height;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(i * w + 1, size.height - h, math.max(1, w - 2), h),
            const Radius.circular(2),
          ),
          Paint()..color = color.withValues(alpha: .85),
        );
      }
      return;
    }
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final p = Offset(
        i * size.width / math.max(1, values.length - 1),
        size.height * (1 - values[i].clamp(0, 100) / 100),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _paintGauge(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * .86);
    final radius = math.min(size.width * .38, size.height * .72);
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final value = values.isEmpty ? 0.0 : values.last.clamp(0, 100);
    final segments = <({int from, int to, Color color})>[
      (from: 0, to: 60, color: const Color(0xFF35C878)),
      (from: 60, to: 80, color: const Color(0xFFFFC247)),
      (from: 80, to: 100, color: const Color(0xFFFF5B61)),
    ];
    for (final segment in segments) {
      final start = math.pi + segment.from / 100 * math.pi;
      final sweep = (segment.to - segment.from) / 100 * math.pi;
      canvas.drawArc(
        bounds,
        start,
        sweep,
        false,
        Paint()
          ..color = segment.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var pct = 0; pct <= 100; pct += 20) {
      final angle = math.pi + pct / 100 * math.pi;
      final inner = center + Offset(math.cos(angle), math.sin(angle)) * (radius - 12);
      final outer = center + Offset(math.cos(angle), math.sin(angle)) * (radius + 1);
      canvas.drawLine(inner, outer, Paint()..color = Colors.white70..strokeWidth = 1.5);
      final labelPoint = center + Offset(math.cos(angle), math.sin(angle)) * (radius - 27);
      final painter = TextPainter(
        text: TextSpan(
          text: '$pct',
          style: const TextStyle(color: Colors.white70, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, labelPoint - Offset(painter.width / 2, painter.height / 2));
    }
    final needleAngle = math.pi + value / 100 * math.pi;
    final needleEnd = center + Offset(math.cos(needleAngle), math.sin(needleAngle)) * (radius - 30);
    canvas.drawLine(
      center,
      needleEnd,
      Paint()..color = Colors.white..strokeWidth = 3..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 5, Paint()..color = Colors.white);
    final text = TextPainter(
      text: TextSpan(
        text: '${value.round()}%',
        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(center.dx - text.width / 2, center.dy - radius * .62));
  }

  @override
  bool shouldRepaint(covariant SignalPainter old) =>
      old.values != values || old.mode != mode || old.color != color;
}

class SurveyPainter extends CustomPainter {
  const SurveyPainter(
    this.values,
    this.occupied,
    this.cellColors,
    this.selected, {
    this.surface = false,
    this.rotationX = .72,
    this.rotationY = -.62,
    this.zoom = 1,
    this.positiveHits = const [],
    this.layerFilter = 0,
    this.minimumResponse = 0,
    this.livePreviewValue,
    this.livePreviewHit = false,
    this.livePreviewProfileColor,
  });

  final List<double> values;
  final List<bool> occupied;
  final List<Color?> cellColors;
  final int selected;
  final bool surface;
  final double rotationX, rotationY;
  final double zoom;
  final List<bool> positiveHits;
  final int layerFilter;
  final double minimumResponse;
  final int? livePreviewValue;
  final bool livePreviewHit;
  final Color? livePreviewProfileColor;

  bool _isLivePreview(int index) =>
      index == selected && livePreviewValue != null;

  Color _responseColor(double value) {
    final t = (value.clamp(0, 100) / 100).toDouble();
    const low = Color(0xFF2856A6);
    const mid = Color(0xFF16B8A6);
    const high = Color(0xFFFFC247);
    const peak = Color(0xFFE85152);
    if (t < .35) return Color.lerp(low, mid, t / .35)!;
    if (t < .75) return Color.lerp(mid, high, (t - .35) / .40)!;
    return Color.lerp(high, peak, (t - .75) / .25)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (surface) {
      _paintSurface(canvas, size);
    } else {
      _paintHeatmap(canvas, size);
    }
  }

  Color _baseColor(int index) => cellColors[index] ?? const Color(0xFF42D6C3);

  bool _passesLayer(int index) {
    final hit = index < positiveHits.length && positiveHits[index];
    final response = values[index];
    return switch (layerFilter) {
      1 => hit,
      2 => response >= minimumResponse,
      3 => hit && response >= minimumResponse,
      _ => true,
    };
  }

  bool includesCell(int index) =>
      index >= 0 && index < occupied.length && occupied[index] && _passesLayer(index);

  void _paintHeatmap(Canvas canvas, Size size) {
    final cellW = size.width / 8, cellH = size.height / 8;
    for (var i = 0; i < 64; i++) {
      final rect = Rect.fromLTWH(
        (i % 8) * cellW + 2,
        (i ~/ 8) * cellH + 2,
        cellW - 4,
        cellH - 4,
      );
      final savedVisible = includesCell(i);
      final preview = _isLivePreview(i);
      final visible = savedVisible || preview;
      final response = preview ? livePreviewValue!.toDouble() : values[i];
      final t = (response.clamp(0, 100) / 100).toDouble();
      final fill = visible
          ? _responseColor(response).withValues(alpha: .55 + .4 * t)
          : const Color(0xFF192827);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = fill,
      );

      // Thin top bar is the assigned/profile-label color; it does not encode
      // response intensity. Red corner dot is the independent hit flag.
      final profile = preview
          ? livePreviewProfileColor
          : (occupied[i] ? _baseColor(i) : null);
      if (visible && profile != null) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(rect.left, rect.top, rect.width, 3),
            const Radius.circular(3),
          ),
          Paint()..color = profile,
        );
      }
      final hit = preview ? livePreviewHit :
          (i < positiveHits.length && positiveHits[i]);
      if (visible && hit) {
        canvas.drawCircle(
          Offset(rect.right - 6, rect.top + 7),
          3.3,
          Paint()..color = const Color(0xFFFF5C5C),
        );
        canvas.drawCircle(
          Offset(rect.right - 6, rect.top + 7),
          3.3,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8,
        );
      }
      final outline = Paint()
        ..color = preview
            ? const Color(0xFF42D6C3)
            : (i == selected
                ? const Color(0xFFE39A62)
                : (visible && hit ? const Color(0xFFFF7777) : Colors.white12))
        ..style = PaintingStyle.stroke
        ..strokeWidth = preview || i == selected ? 2.5 : 1;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        outline,
      );
      if (visible) {
        final text = TextPainter(
          text: TextSpan(
            text: '${response.round()}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: cellW - 8);
        text.paint(
          canvas,
          Offset(
            rect.center.dx - text.width / 2,
            rect.center.dy - text.height / 2,
          ),
        );
        if (preview) {
          final tag = TextPainter(
            text: const TextSpan(
              text: 'LIVE',
              style: TextStyle(color: Color(0xFFB7FFF4), fontSize: 6, fontWeight: FontWeight.bold),
            ),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: cellW - 8);
          tag.paint(canvas, Offset(rect.left + 3, rect.bottom - tag.height - 2));
        }
      }
    }
  }

  void _paintSurface(Canvas canvas, Size size) {
    final scale = math.min(size.width * .082, size.height * .075) * zoom;
    final origin = Offset(size.width * .5, size.height * .54);
    final cosY = math.cos(rotationY), sinY = math.sin(rotationY);
    final cosX = math.cos(rotationX), sinX = math.sin(rotationX);

    Offset project(double x, double y, double z) {
      final rx = x * cosY + z * sinY;
      final rz = -x * sinY + z * cosY;
      final ry = y * cosX - rz * sinX;
      final rz2 = y * sinX + rz * cosX;
      return Offset(
        origin.dx + rx * scale,
        origin.dy + ry * scale - rz2 * scale * 1.5,
      );
    }

    bool usable(int i) => includesCell(i);
    double response(int i) => (values[i].clamp(0, 100) / 100).toDouble();
    final interpolatedCells = <int>{};

    // Bilinear interpolation is drawn only inside a complete 2x2 block of
    // captured cells. It smooths the measured surface; it is not a 3D object,
    // depth, size, or shape reconstruction.
    const subdivisions = 4;
    for (var sum = 12; sum >= 0; sum--) {
      for (var y = 6; y >= 0; y--) {
        final x = sum - y;
        if (x < 0 || x > 6) continue;
        final i00 = y * 8 + x;
        final i10 = i00 + 1;
        final i01 = i00 + 8;
        final i11 = i01 + 1;
        if (![i00, i10, i01, i11].every(usable)) continue;
        interpolatedCells.addAll([i00, i10, i01, i11]);
        double valueAt(double u, double v) {
          final top = response(i00) * (1 - u) + response(i10) * u;
          final bottom = response(i01) * (1 - u) + response(i11) * u;
          return top * (1 - v) + bottom * v;
        }

        for (var sy = 0; sy < subdivisions; sy++) {
          for (var sx = 0; sx < subdivisions; sx++) {
            final u0 = sx / subdivisions, u1 = (sx + 1) / subdivisions;
            final v0 = sy / subdivisions, v1 = (sy + 1) / subdivisions;
            final t = valueAt((u0 + u1) / 2, (v0 + v1) / 2);
            final z = .04 + t * .88;
            final a = project(x + u0 - 3.5, y + v0 - 3.5, z);
            final b = project(x + u1 - 3.5, y + v0 - 3.5, z);
            final c = project(x + u1 - 3.5, y + v1 - 3.5, z);
            final d = project(x + u0 - 3.5, y + v1 - 3.5, z);
            final path = Path()
              ..moveTo(a.dx, a.dy)
              ..lineTo(b.dx, b.dy)
              ..lineTo(c.dx, c.dy)
              ..lineTo(d.dx, d.dy)
              ..close();
            canvas.drawPath(
              path,
              Paint()
                ..color = _responseColor(t * 100).withValues(alpha: .58 + .4 * t),
            );
            canvas.drawPath(
              path,
              Paint()
                ..color = Colors.white24
                ..style = PaintingStyle.stroke
                ..strokeWidth = .45,
            );
          }
        }
      }
    }

    // Retain measured cells around the edges and incomplete patches.
    for (var sum = 14; sum >= 0; sum--) {
      for (var y = 7; y >= 0; y--) {
        final x = sum - y;
        if (x < 0 || x > 7) continue;
        final i = y * 8 + x;
        if (!usable(i) || interpolatedCells.contains(i)) continue;
        final t = response(i);
        final z = .04 + t * .88;
        final a = project(x - 3.5, y - 3.5, z);
        final b = project(x + 1 - 3.5, y - 3.5, z);
        final c = project(x + 1 - 3.5, y + 1 - 3.5, z);
        final d = project(x - 3.5, y + 1 - 3.5, z);
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(c.dx, c.dy)
          ..lineTo(d.dx, d.dy)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..color = _responseColor(values[i]).withValues(alpha: .58 + .4 * t),
        );
        canvas.drawPath(
          path,
          Paint()
            ..color = i == selected ? const Color(0xFFFFB36C) : Colors.white30
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == selected ? 2 : .8,
        );
        final label = TextPainter(
          text: TextSpan(
            text: '${values[i].round()}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final center = project(x - 3, y - 3, z + .015);
        label.paint(
          canvas,
          Offset(center.dx - label.width / 2, center.dy - label.height / 2),
        );
      }
    }
    for (var i = 0; i < 64; i++) {
      if (!usable(i)) continue;
      final x = i % 8, y = i ~/ 8;
      final t = response(i);
      final center = project(x - 3, y - 3, .04 + t * .88 + .035);
      final hit = i < positiveHits.length && positiveHits[i];
      canvas.drawCircle(center, 4.2, Paint()..color = _responseColor(values[i]));
      canvas.drawCircle(center, 2.1, Paint()..color = _baseColor(i));
      if (hit) {
        canvas.drawCircle(
          center,
          6.5,
          Paint()
            ..color = const Color(0xFFFF5C5C)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
      if (i == selected) {
        canvas.drawCircle(
          center,
          8.5,
          Paint()
            ..color = const Color(0xFFFFB36C)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
      final label = TextPainter(
        text: TextSpan(
          text: '${values[i].round()}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 8,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        Offset(center.dx - label.width / 2, center.dy - label.height - 4),
      );
    }
    if (livePreviewValue != null) {
      final x = selected % 8, y = selected ~/ 8;
      final t = (livePreviewValue!.clamp(0, 100) / 100).toDouble();
      final z = .04 + t * .88;
      final a = project(x - 3.5, y - 3.5, z + .02);
      final b = project(x + 1 - 3.5, y - 3.5, z + .02);
      final c = project(x + 1 - 3.5, y + 1 - 3.5, z + .02);
      final d = project(x - 3.5, y + 1 - 3.5, z + .02);
      final previewPath = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..lineTo(d.dx, d.dy)
        ..close();
      canvas.drawPath(
        previewPath,
        Paint()..color = _responseColor(livePreviewValue!.toDouble()).withValues(alpha: .82),
      );
      canvas.drawPath(
        previewPath,
        Paint()
          ..color = const Color(0xFF42D6C3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final previewCenter = project(x - 3, y - 3, z + .04);
      if (livePreviewProfileColor != null) {
        canvas.drawCircle(
          previewCenter,
          3,
          Paint()..color = livePreviewProfileColor!,
        );
      }
      if (livePreviewHit) {
        canvas.drawCircle(
          previewCenter,
          7,
          Paint()
            ..color = const Color(0xFFFF5C5C)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
      final liveLabel = TextPainter(
        text: TextSpan(
          text: '${livePreviewValue}% LIVE',
          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width * .45);
      liveLabel.paint(canvas, Offset(previewCenter.dx - liveLabel.width / 2, previewCenter.dy - liveLabel.height - 7));
    }

    final text = TextPainter(
      text: const TextSpan(
        text: 'RESPONSE INTENSITY · HEIGHT IS RELATIVE, NOT DEPTH',
        style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: .6),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    text.paint(canvas, Offset(4, size.height - 16));
  }

  @override
  bool shouldRepaint(covariant SurveyPainter old) =>
      old.values != values ||
      old.occupied != occupied ||
      old.cellColors != cellColors ||
      old.selected != selected ||
      old.surface != surface ||
      old.rotationX != rotationX ||
      old.rotationY != rotationY ||
      old.zoom != zoom ||
      old.positiveHits != positiveHits ||
      old.layerFilter != layerFilter ||
      old.minimumResponse != minimumResponse ||
      old.livePreviewValue != livePreviewValue ||
      old.livePreviewHit != livePreviewHit ||
      old.livePreviewProfileColor != livePreviewProfileColor;
}
