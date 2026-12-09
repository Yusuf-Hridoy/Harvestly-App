import 'dart:typed_data';

/// SHA-256, written out here rather than taken from a package.
///
/// Leaf check turns a photo's bytes into a fixed answer, and the brief asks
/// for SHA-256 to do it. Harvestly is only allowed the packages the phase
/// approved, so the hash lives here instead. It is the plain algorithm from
/// the standard, with no shortcuts, and `sha256_test.dart` checks it against
/// the published test vectors.
class Sha256 {
  const Sha256._();

  /// The first 32 bits of the fractional parts of the cube roots of the
  /// first 64 primes, which is where these numbers come from.
  static const List<int> _k = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  /// The 32 bytes of the hash of [data].
  static Uint8List hash(List<int> data) {
    // The eight starting words: the fractional parts of the square roots
    // of the first eight primes.
    final Uint32List state = Uint32List.fromList(<int>[
      0x6a09e667,
      0xbb67ae85,
      0x3c6ef372,
      0xa54ff53a,
      0x510e527f,
      0x9b05688c,
      0x1f83d9ab,
      0x5be0cd19,
    ]);

    final Uint8List padded = _pad(data);
    final Uint32List words = Uint32List(64);

    for (int block = 0; block < padded.length; block += 64) {
      for (int i = 0; i < 16; i++) {
        final int at = block + i * 4;
        words[i] =
            (padded[at] << 24) |
            (padded[at + 1] << 16) |
            (padded[at + 2] << 8) |
            padded[at + 3];
      }
      for (int i = 16; i < 64; i++) {
        final int s0 =
            _rotate(words[i - 15], 7) ^
            _rotate(words[i - 15], 18) ^
            (words[i - 15] >> 3);
        final int s1 =
            _rotate(words[i - 2], 17) ^
            _rotate(words[i - 2], 19) ^
            (words[i - 2] >> 10);
        words[i] = _add(_add(words[i - 16], s0), _add(words[i - 7], s1));
      }

      int a = state[0];
      int b = state[1];
      int c = state[2];
      int d = state[3];
      int e = state[4];
      int f = state[5];
      int g = state[6];
      int h = state[7];

      for (int i = 0; i < 64; i++) {
        final int s1 = _rotate(e, 6) ^ _rotate(e, 11) ^ _rotate(e, 25);
        final int ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final int temp1 = _add(_add(_add(h, s1), _add(ch, _k[i])), words[i]);
        final int s0 = _rotate(a, 2) ^ _rotate(a, 13) ^ _rotate(a, 22);
        final int maj = (a & b) ^ (a & c) ^ (b & c);
        final int temp2 = _add(s0, maj);

        h = g;
        g = f;
        f = e;
        e = _add(d, temp1);
        d = c;
        c = b;
        b = a;
        a = _add(temp1, temp2);
      }

      state[0] = _add(state[0], a);
      state[1] = _add(state[1], b);
      state[2] = _add(state[2], c);
      state[3] = _add(state[3], d);
      state[4] = _add(state[4], e);
      state[5] = _add(state[5], f);
      state[6] = _add(state[6], g);
      state[7] = _add(state[7], h);
    }

    final Uint8List out = Uint8List(32);
    for (int i = 0; i < 8; i++) {
      out[i * 4] = (state[i] >> 24) & 0xff;
      out[i * 4 + 1] = (state[i] >> 16) & 0xff;
      out[i * 4 + 2] = (state[i] >> 8) & 0xff;
      out[i * 4 + 3] = state[i] & 0xff;
    }
    return out;
  }

  /// The hash written out as 64 lowercase hex characters.
  static String hex(List<int> data) {
    final StringBuffer out = StringBuffer();
    for (final int byte in hash(data)) {
      out.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return out.toString();
  }

  /// Appends a 1 bit, then zeros, then the length in bits, so the whole
  /// message is a round number of 64 byte blocks.
  static Uint8List _pad(List<int> data) {
    final int bitLength = data.length * 8;
    int padded = data.length + 1;
    while (padded % 64 != 56) {
      padded++;
    }
    final Uint8List out = Uint8List(padded + 8)..setRange(0, data.length, data);
    out[data.length] = 0x80;
    // The length goes in the last eight bytes, biggest byte first.
    for (int i = 0; i < 8; i++) {
      out[out.length - 1 - i] = (bitLength >> (8 * i)) & 0xff;
    }
    return out;
  }

  /// Rotates a 32 bit word right by [by] bits.
  static int _rotate(int word, int by) =>
      ((word >> by) | (word << (32 - by))) & 0xffffffff;

  /// Adds two words and throws away anything above 32 bits.
  static int _add(int left, int right) => (left + right) & 0xffffffff;
}
