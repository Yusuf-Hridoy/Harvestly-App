import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/diary_models.dart';
import 'package:harvestly/data/photo_store.dart';

void main() {
  late Directory root;
  late PhotoStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('harvestly-photos');
    store = PhotoStore(root: root);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// A small file standing in for a picture.
  File source(String name, [String text = 'picture']) {
    final File file = File('${root.path}${Platform.pathSeparator}$name');
    file.writeAsStringSync(text);
    return file;
  }

  group('folders', () {
    test(
      'each account gets its own, made when it is first asked for',
      () async {
        final Directory farmer = await store.folderFor('farmer');
        final Directory poultry = await store.folderFor('poultry');

        expect(farmer.existsSync(), isTrue);
        expect(poultry.existsSync(), isTrue);
        expect(farmer.path, isNot(poultry.path));
        expect(farmer.path, contains(PhotoStore.folderName));
      },
    );
  });

  group('copying a picture in', () {
    test('it lands in the account folder with a new name', () async {
      final PhotoRef photo = await store.copyIn('farmer', source('in.jpg'));

      expect(photo.isFile, isTrue);
      expect(photo.fileName, endsWith('.jpg'));
      final File kept = await store.fileFor('farmer', photo);
      expect(kept.existsSync(), isTrue);
      expect(kept.readAsStringSync(), 'picture');
    });

    test('the picture it came from is left alone', () async {
      final File from = source('keep.jpg');
      await store.copyIn('farmer', from);
      expect(from.existsSync(), isTrue);
    });

    test('two copies of the same picture get different names', () async {
      final File from = source('twice.jpg');
      final PhotoRef first = await store.copyIn('farmer', from);
      final PhotoRef second = await store.copyIn('farmer', from);
      expect(first.fileName, isNot(second.fileName));
    });

    test('one account cannot see another one"s photos', () async {
      final PhotoRef photo = await store.copyIn('farmer', source('mine.jpg'));
      final File elsewhere = await store.fileFor('poultry', photo);
      expect(elsewhere.existsSync(), isFalse);
    });
  });

  group('deleting', () {
    test('one photo goes', () async {
      final PhotoRef photo = await store.copyIn('farmer', source('one.jpg'));
      await store.delete('farmer', photo);
      expect((await store.fileFor('farmer', photo)).existsSync(), isFalse);
    });

    test('deleting one that is already gone is quiet', () async {
      final PhotoRef photo = await store.copyIn('farmer', source('two.jpg'));
      await store.delete('farmer', photo);
      await store.delete('farmer', photo);
      expect((await store.fileFor('farmer', photo)).existsSync(), isFalse);
    });

    test('a sample has no file, so nothing happens', () async {
      await store.delete('farmer', const PhotoRef.sample('leaf_spot.png'));
      final Directory folder = await store.folderFor('farmer');
      expect(folder.listSync(), isEmpty);
    });

    test('a list goes in one go, samples and all', () async {
      final PhotoRef one = await store.copyIn('farmer', source('a.jpg'));
      final PhotoRef two = await store.copyIn('farmer', source('b.jpg'));
      await store.deleteAll('farmer', <PhotoRef>[
        one,
        two,
        const PhotoRef.sample('leaf_spot.png'),
      ]);
      final Directory folder = await store.folderFor('farmer');
      expect(folder.listSync(), isEmpty);
    });

    test('the whole folder goes, and only that account"s', () async {
      await store.copyIn('farmer', source('f.jpg'));
      final PhotoRef other = await store.copyIn('poultry', source('p.jpg'));

      await store.deleteAccountFolder('farmer');

      expect((await store.folderFor('farmer')).listSync(), isEmpty);
      expect((await store.fileFor('poultry', other)).existsSync(), isTrue);
    });
  });

  group('is it still there', () {
    test('a sample always counts as there', () async {
      expect(
        await store.exists('farmer', const PhotoRef.sample('leaf_spot.png')),
        isTrue,
      );
    });

    test('a saved photo says so either way', () async {
      final PhotoRef photo = await store.copyIn('farmer', source('e.jpg'));
      expect(await store.exists('farmer', photo), isTrue);
      await store.delete('farmer', photo);
      expect(await store.exists('farmer', photo), isFalse);
    });
  });

  group('tidying up', () {
    test('a file no entry points at is removed', () async {
      final PhotoRef kept = await store.copyIn('farmer', source('keep.jpg'));
      final PhotoRef orphan = await store.copyIn('farmer', source('lost.jpg'));

      final int removed = await store.removeOrphans('farmer', <PhotoRef>[kept]);

      expect(removed, 1);
      expect((await store.fileFor('farmer', kept)).existsSync(), isTrue);
      expect((await store.fileFor('farmer', orphan)).existsSync(), isFalse);
    });

    test('samples in the list do not drag files in with them', () async {
      final PhotoRef kept = await store.copyIn('farmer', source('k.jpg'));
      final int removed = await store.removeOrphans('farmer', <PhotoRef>[
        kept,
        const PhotoRef.sample('leaf_spot.png'),
      ]);
      expect(removed, 0);
    });

    test('nothing to keep means the folder is emptied', () async {
      await store.copyIn('farmer', source('x.jpg'));
      await store.copyIn('farmer', source('y.jpg'));

      expect(await store.removeOrphans('farmer', <PhotoRef>[]), 2);
      expect((await store.folderFor('farmer')).listSync(), isEmpty);
    });

    test('one account"s tidy-up leaves another alone', () async {
      final PhotoRef other = await store.copyIn('poultry', source('p2.jpg'));
      await store.copyIn('farmer', source('f2.jpg'));

      await store.removeOrphans('farmer', <PhotoRef>[]);

      expect((await store.fileFor('poultry', other)).existsSync(), isTrue);
    });
  });

  group('names', () {
    test('the ending is kept', () {
      expect(PhotoStore.newName('a/b/photo.png'), endsWith('.png'));
      expect(PhotoStore.newName('a/b/photo.JPEG'), endsWith('.jpeg'));
    });

    test('an odd ending falls back to jpg', () {
      expect(PhotoStore.newName('a/b/photo'), endsWith('.jpg'));
      expect(PhotoStore.newName('a/b/photo.something'), endsWith('.jpg'));
    });
  });
}
