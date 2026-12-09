import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/shared/logic/sha256.dart';

void main() {
  // The published test vectors for SHA-256.
  test('the empty message', () {
    expect(
      Sha256.hex(<int>[]),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  test('abc', () {
    expect(
      Sha256.hex(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('a message that spans two blocks', () {
    expect(
      Sha256.hex(
        utf8.encode('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
      ),
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    );
  });

  test('a long message', () {
    expect(
      Sha256.hex(utf8.encode('a' * 1000000)),
      'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
    );
  });
}
