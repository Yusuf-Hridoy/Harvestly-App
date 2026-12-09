import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/diary_models.dart';
import 'package:harvestly/data/leaf_check_rules.dart';

/// Bytes whose SHA-256 starts with a byte that picks [wanted].
///
/// The rule is "first byte of the hash, modulo 4", so finding one of each
/// is a matter of trying short messages until one lands.
Uint8List bytesFor(int wanted) {
  for (int seed = 0; seed < 5000; seed++) {
    final Uint8List bytes = Uint8List.fromList(<int>[
      seed & 0xff,
      (seed >> 8) & 0xff,
      seed % 7,
    ]);
    if (LeafCheckRules.forBytes(bytes).result == LeafResult.values[wanted].id) {
      return bytes;
    }
  }
  throw StateError('no bytes found for ${LeafResult.values[wanted].id}');
}

void main() {
  group('the four samples', () {
    test('each one always gives the same answer', () {
      expect(
        LeafCheckRules.forSample(const PhotoRef.sample('leaf_healthy.png')),
        isA<LeafCheckRecord>()
            .having((LeafCheckRecord r) => r.result, 'result', 'healthy')
            .having((LeafCheckRecord r) => r.confidence, 'confidence', 96),
      );
      expect(
        LeafCheckRules.forSample(const PhotoRef.sample('leaf_spot.png')),
        isA<LeafCheckRecord>()
            .having((LeafCheckRecord r) => r.result, 'result', 'spot')
            .having((LeafCheckRecord r) => r.confidence, 'confidence', 82),
      );
      expect(
        LeafCheckRules.forSample(const PhotoRef.sample('leaf_yellow.png')),
        isA<LeafCheckRecord>()
            .having((LeafCheckRecord r) => r.result, 'result', 'yellow')
            .having((LeafCheckRecord r) => r.confidence, 'confidence', 74),
      );
      expect(
        LeafCheckRules.forSample(const PhotoRef.sample('leaf_pests.png')),
        isA<LeafCheckRecord>()
            .having((LeafCheckRecord r) => r.result, 'result', 'pests')
            .having((LeafCheckRecord r) => r.confidence, 'confidence', 88),
      );
    });

    test('a photo the app saved is not a sample', () {
      expect(LeafCheckRules.forSample(const PhotoRef.file('a.jpg')), isNull);
    });

    test('an asset that is not one of the four is not a sample', () {
      expect(
        LeafCheckRules.forSample(const PhotoRef.sample('leaf_other.png')),
        isNull,
      );
    });
  });

  group('any other photo', () {
    test('the same bytes always give the same answer', () {
      final Uint8List bytes = Uint8List.fromList(<int>[1, 2, 3, 4, 5]);
      final LeafCheckRecord first = LeafCheckRules.forBytes(bytes);
      final LeafCheckRecord again = LeafCheckRules.forBytes(
        Uint8List.fromList(<int>[1, 2, 3, 4, 5]),
      );
      expect(again.result, first.result);
      expect(again.confidence, first.confidence);
    });

    test('different bytes can give a different answer', () {
      final Set<String> seen = <String>{};
      for (int i = 0; i < 200; i++) {
        seen.add(
          LeafCheckRules.forBytes(Uint8List.fromList(<int>[i, i + 1])).result,
        );
      }
      expect(seen.length, greaterThan(1));
    });

    test('all four results can come out of it', () {
      final Set<String> seen = <String>{};
      for (int i = 0; i < 400; i++) {
        seen.add(
          LeafCheckRules.forBytes(
            Uint8List.fromList(<int>[i & 0xff, (i >> 8) & 0xff]),
          ).result,
        );
      }
      expect(seen, <String>{'healthy', 'spot', 'yellow', 'pests'});
    });

    test('each result can be reached on purpose', () {
      for (int i = 0; i < 4; i++) {
        expect(
          LeafCheckRules.forBytes(bytesFor(i)).result,
          LeafResult.values[i].id,
        );
      }
    });

    test('confidence always sits between 60 and 95', () {
      for (int i = 0; i < 500; i++) {
        final int confidence = LeafCheckRules.forBytes(
          Uint8List.fromList(<int>[i & 0xff, (i >> 8) & 0xff, i % 13]),
        ).confidence;
        expect(confidence, greaterThanOrEqualTo(60));
        expect(confidence, lessThanOrEqualTo(95));
      }
    });

    test('an empty file still gives an answer', () {
      final LeafCheckRecord record = LeafCheckRules.forBytes(Uint8List(0));
      expect(<String>[
        'healthy',
        'spot',
        'yellow',
        'pests',
      ], contains(record.result));
    });
  });

  group('what each result says', () {
    test('every result has a title, a tag and three lines of advice', () {
      for (final LeafResult result in LeafResult.values) {
        expect(result.title, isNotEmpty);
        expect(result.tag, isNotEmpty);
        expect(result.advice, hasLength(3));
      }
    });

    test('only Healthy looks good', () {
      expect(LeafResult.healthy.needsCare, isFalse);
      expect(LeafResult.healthy.tag, 'Looks good');
      for (final LeafResult result in <LeafResult>[
        LeafResult.spot,
        LeafResult.yellow,
        LeafResult.pests,
      ]) {
        expect(result.needsCare, isTrue);
        expect(result.tag, 'Needs care');
      }
    });

    test('an id that means nothing falls back to healthy', () {
      expect(LeafResult.fromId('nonsense'), LeafResult.healthy);
      expect(LeafResult.fromId(null), LeafResult.healthy);
    });

    test('the note and the chip read the way the brief says', () {
      const LeafCheckRecord record = LeafCheckRecord(
        result: 'spot',
        confidence: 82,
      );
      expect(LeafCheckRules.noteFor(record), 'Leaf check: Leaf spot (82%).');
      expect(LeafCheckRules.chipFor(record), 'Leaf spot · 82%');
    });
  });
}
