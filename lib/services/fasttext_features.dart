import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:unorm_dart/unorm_dart.dart' as unicode;

/// Input contract of the FastTextDomainFusion export in train_model.py.
class FastTextFeatures {
  final Int64List ngrams;
  final Float32List tabular;

  FastTextFeatures._(this.ngrams, this.tabular);

  static final _words = RegExp(r'[\p{L}\p{N}_]+', unicode: true);
  static final _symbols = RegExp(
    r'[\p{So}\p{Sk}\u{1F300}-\u{1FAFF}\u2600-\u27BF\u0964\u0965]',
    unicode: true,
  );
  static final _marks = RegExp(r'\p{Mn}', unicode: true);
  static final _controls = RegExp(r'[\p{Cc}\uFFFD]', unicode: true);
  static final _letters = RegExp(r'\p{L}', unicode: true);
  static final _digits = RegExp(r'\p{Nd}', unicode: true);
  static final _spaces = RegExp(r'\s+');
  static final _urls = RegExp(
    r'(?:https?://[^\s]+|www\.[^\s]+|[a-zA-Z0-9-]+\.[a-zA-Z]{2,}(?:/[^\s]*)?)',
  );
  // Python's re uses Unicode word boundaries and decimal digits by default.
  // Dart's \b and \d otherwise match ASCII even in Unicode mode.
  static RegExp _domainPattern(String source) {
    const word = r'[\p{L}\p{N}_]';
    const boundary = '(?:(?<=$word)(?!$word)|(?<!$word)(?=$word))';
    return RegExp(
      source.replaceAll(r'\b', boundary).replaceAll(r'\d', r'\p{Nd}'),
      unicode: true,
    );
  }

  static final _ip = _domainPattern(r'\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b');
  static final _phone = _domainPattern(r'\b(?:\+?91[\s-]?)?[6-9]\d{9}\b');
  static final _currency = RegExp(r'(?:₹|rs\.?|inr|lakh|crore)');
  static const _shorteners = [
    'bit.do',
    'bit.ly',
    'buff.ly',
    'cutt.ly',
    'goo.gl',
    'is.gd',
    'ow.ly',
    'rb.gy',
    'shorturl.at',
    't.co',
    'tinyurl.com',
  ];
  static final _urgency = [
    r'\bdigital\s+arrest\b',
    r'\barrest\s+warrant\b',
    r'\bmumbai\s+police\b',
    r'\bdelhi\s+police\b',
    r'\bcyber\s+crime\b',
    r'\bcbi\b',
    r'\bcustoms\s+department\b',
    r'\benforcement\s+directorate\b',
    r'\bmoney\s+laundering\b',
    r'\bpolice\s+notice\b',
    r'\blaw\s+enforcement\b',
    r'\bcourt\s+notice\b',
    r'\baccount\s+(blocked|frozen|deactivated|suspended)\b',
    r'\bkyc\s+(update|pending|expired|verification)\b',
    r'\bpan\s+(card\s+)?(link|update|blocked)\b',
    r'\baadhaar\s+(link|update|suspend)\b',
    r'\belectricity\s+(power\s+)?(disconnect|cut)\b',
    r'\bbill\s+(due\s+)?tonight\b',
    r'\bsbi\s+netbanking\b',
    r'\bsim\s+(block|deactivate)\b',
    r'\blucky\s+draw\b',
    r'\bwon\s+(rs\.?|inr|₹)\b',
    r'\bkbc\b',
    r'\bpart[- ]time\s+job\b',
    r'\bdaily\s+(income|earning)\b',
    r'\brate\s+hotels\b',
    r'\byoutube\s+like\b',
    r'\btelegram\s+task\b',
  ].map(_domainPattern).toList();
  static final _promotions = [
    r'\b\d+%\s+off\b',
    r'\bflat\s+\d+%\b',
    r'\bdiscount\b',
    r'\bbogo\b',
    r'\bbuy\s+1\s+get\s+1\b',
    r'\bcoupon\b',
    r'\bpromo\s*code\b',
    r'\bflash\s+sale\b',
    r'\bend\s+of\s+season\b',
    r'\bclearance\s+sale\b',
    r'\bfree\s+delivery\b',
    r'\bcashback\b',
    r'\bexclusive\s+offer\b',
    r'\bsave\s+upto\b',
    r'\b(flats?|apartments?|plots?|bhk|villas?|real\s+estate|site\s+visit|stamp\s+duty)\b',
    r'\b(pre[- ]?approved|personal\s+loan|home\s+loan|credit\s+card|car\s+loan|instant\s+loan|zero\s+down\s+payment)\b',
    r'\b(insurance|premium|policy|mutual\s+fund|demat|stock\s+tips)\b',
    r'\b(admissions?\s+open|coaching|training\s+course)\b',
  ].map(_domainPattern).toList();

  static String _normalize(String body) {
    final buffer = StringBuffer();
    for (final cp in unicode.nfc(body).runes) {
      final ch = String.fromCharCode(cp);
      if (_symbols.hasMatch(ch)) {
        buffer.write(' $ch ');
      } else if ((cp >= 0x900 && cp <= 0xd7f) ||
          (!_marks.hasMatch(ch) && !_controls.hasMatch(ch))) {
        buffer.write(ch);
      }
    }
    return buffer.toString().replaceAll(_spaces, ' ').trim();
  }

  static final _crcTable = Uint32List.fromList(
    List.generate(256, (i) {
      var crc = i;
      for (var bit = 0; bit < 8; bit++) {
        crc = (crc >>> 1) ^ ((crc & 1) == 1 ? 0xedb88320 : 0);
      }
      return crc;
    }),
  );

  static int _bucket(String gram) {
    var crc = 0xffffffff;
    for (final byte in utf8.encode(gram)) {
      crc = _crcTable[(crc ^ byte) & 0xff] ^ (crc >>> 8);
    }
    return ((crc ^ 0xffffffff) % 59999) + 1;
  }

  factory FastTextFeatures.fromBody(String body) {
    final text = _normalize(body);
    final lower = text.toLowerCase();
    final ids = <int>[];
    for (final match in _words.allMatches(lower)) {
      final word = '<${match[0]}>'.runes.toList();
      for (var n = 3; n <= 5; n++) {
        for (var i = 0; i + n <= word.length; i++) {
          ids.add(_bucket(String.fromCharCodes(word, i, i + n)));
        }
      }
    }
    final letters = _letters.allMatches(text).map((m) => m[0]!);
    final upper = letters
        .where((c) => c == c.toUpperCase() && c != c.toLowerCase())
        .length;
    final length = text.runes.length;
    final devanagari = text.runes.any((c) => c >= 0x900 && c <= 0x97f);
    final dravidian = text.runes.any((c) => c >= 0xb80 && c <= 0xd7f);
    return FastTextFeatures._(
      Int64List.fromList(ids.isEmpty ? [1] : ids),
      Float32List.fromList([
        _urls.allMatches(text).length.toDouble(),
        _shorteners.any(lower.contains) || lower.contains('[url_shortener]')
            ? 1
            : 0,
        _ip.hasMatch(text) || lower.contains('[url_ip]') ? 1 : 0,
        lower.contains('.apk') || lower.contains('[url_apk]') ? 1 : 0,
        _phone.hasMatch(text) || lower.contains('[phone_num]') ? 1 : 0,
        _currency.allMatches(lower).length.toDouble(),
        _urgency.where((p) => p.hasMatch(lower)).length.toDouble(),
        _promotions.where((p) => p.hasMatch(lower)).length.toDouble(),
        letters.isEmpty ? 0 : upper / letters.length,
        _digits.allMatches(text).length / math.max(length, 1),
        math.min(length / 200, 2),
        (devanagari ? 1.0 : 0.0) + (dravidian ? 2.0 : 0.0),
      ]),
    );
  }
}
