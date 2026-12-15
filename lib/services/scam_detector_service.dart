import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../models/sms_message.dart';
import 'fasttext_features.dart';

class ScamDetectionResult {
  final SmsCategory category;
  final double threatScore;

  const ScamDetectionResult(this.category, this.threatScore);

  factory ScamDetectionResult.fromLogits(List<dynamic> logits) {
    if (logits.length != SmsCategory.values.length ||
        logits.any((v) => v is! num || !v.isFinite)) {
      throw const FormatException('Expected four finite fastText logits');
    }
    final scores = logits.cast<num>();
    final highest = scores.reduce(math.max);
    final weights = scores.map((score) => math.exp(score - highest)).toList();
    return ScamDetectionResult(
      SmsCategory.values[scores.indexOf(highest)],
      weights[SmsCategory.scam.index] / weights.reduce((a, b) => a + b),
    );
  }
}

class ScamDetectorService {
  static final instance = ScamDetectorService._();
  ScamDetectorService._();

  OrtSession? _session;

  Future<void> initialize() async {
    _session ??= await OnnxRuntime().createSessionFromAsset(
      'assets/ml/silverguard_fasttext_fusion.onnx',
    );
  }

  Future<ScamDetectionResult> detectScam(String body) async {
    final session = _session;
    if (session == null) throw StateError('Model has not been loaded');
    if (body.trim().isEmpty) {
      return const ScamDetectionResult(SmsCategory.ham, 0);
    }

    final features = FastTextFeatures.fromBody(body);
    final inputs = <String, OrtValue>{};
    var outputs = <String, OrtValue>{};
    try {
      inputs['ngram_ids'] = await OrtValue.fromList(features.ngrams, [
        features.ngrams.length,
      ]);
      inputs['offsets'] = await OrtValue.fromList(Int64List(1), [1]);
      inputs['tabular'] = await OrtValue.fromList(features.tabular, [1, 12]);
      outputs = await session.run(inputs);
      final logits = await outputs['logits']!.asFlattenedList();
      return ScamDetectionResult.fromLogits(logits);
    } finally {
      await Future.wait(
        [...inputs.values, ...outputs.values].map((v) => v.dispose()),
      );
    }
  }
}
