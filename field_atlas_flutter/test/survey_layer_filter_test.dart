import 'dart:ui' as ui;

import 'package:field_atlas_companion/widgets/field_painters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<double> values() => List<double>.filled(64, 0);
  List<bool> occupied() => List<bool>.filled(64, true);
  List<bool> hits() => List<bool>.filled(64, false);
  List<Color?> colors() => List<Color?>.filled(64, Colors.teal);

  test('all-cells layer includes captured cells only', () {
    final captured = occupied()..[0] = false;
    final painter = SurveyPainter(
      values(),
      captured,
      colors(),
      0,
    );

    expect(painter.includesCell(0), isFalse);
    expect(painter.includesCell(1), isTrue);
    expect(painter.includesCell(-1), isFalse);
    expect(painter.includesCell(64), isFalse);
  });

  test('firmware target-hit layer filters to flagged samples', () {
    final response = values()..[1] = 82;
    final positive = hits()..[0] = true;
    final painter = SurveyPainter(
      response,
      occupied(),
      colors(),
      0,
      positiveHits: positive,
      layerFilter: 1,
    );

    expect(painter.includesCell(0), isTrue);
    expect(painter.includesCell(1), isFalse);
  });

  test('response threshold and combined target/threshold layers work', () {
    final response = values()
      ..[0] = 69
      ..[1] = 70
      ..[2] = 91;
    final positive = hits()..[2] = true;
    final thresholdLayer = SurveyPainter(
      response,
      occupied(),
      colors(),
      0,
      layerFilter: 2,
      minimumResponse: 70,
    );
    final combinedLayer = SurveyPainter(
      response,
      occupied(),
      colors(),
      0,
      positiveHits: positive,
      layerFilter: 3,
      minimumResponse: 70,
    );

    expect(thresholdLayer.includesCell(0), isFalse);
    expect(thresholdLayer.includesCell(1), isTrue);
    expect(thresholdLayer.includesCell(2), isTrue);
    expect(combinedLayer.includesCell(1), isFalse);
    expect(combinedLayer.includesCell(2), isTrue);
  });

  test('live preview paints without becoming a saved or interpolated sample', () {
    final captured = List<bool>.filled(64, false);
    final painter = SurveyPainter(
      values(),
      captured,
      colors(),
      10,
      livePreviewValue: 76,
      livePreviewHit: true,
      livePreviewProfileColor: Colors.amber,
    );
    expect(painter.includesCell(10), isFalse);
    final recorder = ui.PictureRecorder();
    expect(
      () => painter.paint(ui.Canvas(recorder), const Size(400, 400)),
      returnsNormally,
    );
    recorder.endRecording();

    final surfacePreview = SurveyPainter(
      values(),
      captured,
      colors(),
      10,
      surface: true,
      livePreviewValue: 76,
      livePreviewHit: true,
      livePreviewProfileColor: Colors.amber,
    );
    final surfaceRecorder = ui.PictureRecorder();
    expect(
      () => surfacePreview.paint(ui.Canvas(surfaceRecorder), const Size(400, 300)),
      returnsNormally,
    );
    surfaceRecorder.endRecording();
  });

  test('interpolated response surface renders only from captured samples', () {
    final response = values()
      ..[0] = 20
      ..[1] = 45
      ..[8] = 70
      ..[9] = 95;
    final captured = occupied()..[10] = false;
    final painter = SurveyPainter(
      response,
      captured,
      colors(),
      0,
      surface: true,
    );
    final recorder = ui.PictureRecorder();

    expect(
      () => painter.paint(ui.Canvas(recorder), const Size(400, 300)),
      returnsNormally,
    );
    recorder.endRecording();
  });
}
