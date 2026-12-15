import 'package:flutter_test/flutter_test.dart';
import 'package:silverguard/models/sms_message.dart';
import 'package:silverguard/services/fasttext_features.dart';
import 'package:silverguard/services/scam_detector_service.dart';

void main() {
  // Golden values from silverguard.py using the published v2 model.
  test('Unicode subwords and feature ordering match the Python encoder', () {
    final encoded = FastTextFeatures.fromBody('आपका KYC update bit.ly/help');
    expect(encoded.ngrams.length, 45);
    expect(encoded.ngrams.take(12), [
      14493,
      14912,
      34758,
      5382,
      21238,
      46275,
      35921,
      57281,
      48830,
      58686,
      52934,
      18507,
    ]);
    final expected = [1, 1, 0, 0, 0, 0, 1, 0, 3 / 21, 0, 0.135, 1];
    for (var i = 0; i < expected.length; ++i) {
      expect(encoded.tabular[i], closeTo(expected[i], 1e-6));
    }
    expect(FastTextFeatures.fromBody('🔔').ngrams, [1]);
    expect(FastTextFeatures.fromBody('Hi').ngrams, [12648, 18291, 6273]);
    expect(
      FastTextFeatures.fromBody('Cafe\u0301').ngrams,
      FastTextFeatures.fromBody('Café').ngrams,
    );
  });

  test('structural features match reference counts across scripts', () {
    final tabular = FastTextFeatures.fromBody(
      'CBI arrest warrant: call 9876543210 for ₹199 or open '
      'http://192.168.0.1/app.apk. FLAT 50% off! क தமிழ்',
    ).tabular;
    final expected = [1, 0, 1, 1, 1, 1, 2, 2, 0.14, 23 / 102, 0.51, 3];
    for (var i = 0; i < expected.length; i++) {
      expect(tabular[i], closeTo(expected[i], 1e-6));
    }
    final mixed = FastTextFeatures.fromBody('अdiscount १२.१२.१२.१२');
    expect(mixed.tabular[2], 1);
    expect(mixed.tabular[7], 0);
  });

  test('scam probability uses the fourth logit and stable softmax', () {
    for (final category in SmsCategory.values) {
      final logits = List.filled(4, 2000.0)..[category.index] = 2010;
      final result = ScamDetectionResult.fromLogits(logits);
      expect(result.category, category);
      expect(
        result.threatScore,
        category == SmsCategory.scam ? greaterThan(0.99) : lessThan(0.01),
      );
    }
    expect(() => ScamDetectionResult.fromLogits([]), throwsFormatException);
    expect(
      () => ScamDetectionResult.fromLogits([0, 1, double.nan, 3]),
      throwsFormatException,
    );
  });
}
