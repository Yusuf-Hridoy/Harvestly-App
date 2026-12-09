import 'dart:typed_data';

import '../shared/logic/sha256.dart';
import 'diary_models.dart';

/// What a leaf check can say, and what it tells the user to do.
///
/// Leaf check is practice, not real plant advice: there is no model and no
/// internet. The answer comes from the rules below, so the same picture
/// always gives the same answer and a test can count on it.
enum LeafResult {
  healthy('healthy', 'Healthy', 'Looks good', false, <String>[
    'Keep watering the soil, not the leaves.',
    'Check again next week.',
    'No action needed now.',
  ]),
  spot('spot', 'Leaf spot', 'Needs care', true, <String>[
    'Pick off the spotted leaves.',
    'Water the soil, not the leaves.',
    'Check again in 3 days.',
  ]),
  yellow('yellow', 'Yellow leaves', 'Needs care', true, <String>[
    'Check the soil is not too wet.',
    'Add compost or plant food.',
    'Check again in 5 days.',
  ]),
  pests('pests', 'Pests', 'Needs care', true, <String>[
    'Look under the leaves for insects.',
    'Spray with neem oil in the evening.',
    'Check again in 2 days.',
  ]);

  const LeafResult(this.id, this.title, this.tag, this.needsCare, this.advice);

  /// The short name saved with a diary entry.
  final String id;

  /// The heading on the result card, for example "Leaf spot".
  final String title;

  /// The chip next to it: "Looks good" or "Needs care".
  final String tag;

  /// Whether the chip should use the warning colours.
  final bool needsCare;

  /// The three lines under "What to do".
  final List<String> advice;

  /// The result saved under this id, or healthy when the id is unknown.
  static LeafResult fromId(String? id) {
    for (final LeafResult result in LeafResult.values) {
      if (result.id == id) return result;
    }
    return LeafResult.healthy;
  }
}

/// How a photo turns into a leaf check answer.
class LeafCheckRules {
  const LeafCheckRules._();

  /// How long the result screen pretends to think.
  static const Duration checkingWait = Duration(milliseconds: 1500);

  /// The four pictures that ship with the app, and what each always says.
  ///
  /// A sample never hashes anything: it is looked up here, so the numbers
  /// in the brief are the numbers a tester sees every time.
  static const Map<String, LeafCheckRecord> samples = <String, LeafCheckRecord>{
    'leaf_healthy.png': LeafCheckRecord(result: 'healthy', confidence: 96),
    'leaf_spot.png': LeafCheckRecord(result: 'spot', confidence: 82),
    'leaf_yellow.png': LeafCheckRecord(result: 'yellow', confidence: 74),
    'leaf_pests.png': LeafCheckRecord(result: 'pests', confidence: 88),
  };

  /// The name a sample photo is shown under on the sample sheet.
  static const Map<String, String> sampleLabels = <String, String>{
    'leaf_healthy.png': 'Healthy leaf',
    'leaf_spot.png': 'Spotted leaf',
    'leaf_yellow.png': 'Yellow leaf',
    'leaf_pests.png': 'Leaf with holes',
  };

  /// The lowest and highest confidence a hashed photo can get.
  static const int minConfidence = 60;
  static const int confidenceRange = 36;

  /// The answer for a sample picture, or null when it is not one.
  static LeafCheckRecord? forSample(PhotoRef photo) {
    if (!photo.isAsset) return null;
    final String name = photo.value.split('/').last;
    return samples[name];
  }

  /// The answer for any other photo, from the bytes of the file.
  ///
  /// The first byte of the SHA-256 picks the result and the second picks
  /// the confidence, so one file always gives one answer, on any phone.
  static LeafCheckRecord forBytes(Uint8List bytes) {
    final Uint8List hash = Sha256.hash(bytes);
    final LeafResult result = LeafResult.values[hash[0] % 4];
    final int confidence = minConfidence + (hash[1] % confidenceRange);
    return LeafCheckRecord(result: result.id, confidence: confidence);
  }

  /// "Leaf check: Leaf spot (82%)." — the note on a saved leaf check.
  static String noteFor(LeafCheckRecord record) =>
      'Leaf check: ${LeafResult.fromId(record.result).title} '
      '(${record.confidence}%).';

  /// "Leaf spot · 82%" — the chip on a diary card.
  static String chipFor(LeafCheckRecord record) =>
      '${LeafResult.fromId(record.result).title} · ${record.confidence}%';
}
