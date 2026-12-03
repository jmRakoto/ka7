import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The store listing texts (`store/<lang>/`), as APKPure and Uptodown take
/// them.
void main() {
  for (final language in ['fr', 'en']) {
    String read(String name) =>
        File('../store/$language/$name.txt').readAsStringSync().trim();

    group(language, () {
      test('short description: 80 characters at most', () {
        final text = read('short-description');
        expect(text, isNotEmpty);
        expect(text.runes.length, lessThanOrEqualTo(80));
        expect(text, isNot(contains('\n')));
      });

      test('full description: 4000 characters at most', () {
        expect(read('full-description').runes.length, lessThanOrEqualTo(4000));
      });

      test("what's new: 500 characters at most", () {
        expect(read('whats-new').runes.length, lessThanOrEqualTo(500));
      });

      test('music first, downloading after', () {
        final music = language == 'fr' ? 'musique' : 'music';
        for (final name in ['short-description', 'full-description']) {
          final text = read(name).toLowerCase();
          final firstLine = text.split('\n').first;
          expect(firstLine, contains(music), reason: name);
        }
        final full = read('full-description').toLowerCase();
        final download = language == 'fr'
            ? 'ajouter de la musique'
            : 'add music';
        final player = language == 'fr' ? 'un vrai lecteur' : 'a real player';
        expect(full.indexOf(player), lessThan(full.indexOf(download)));
      });

      test('names no tool, no video site', () {
        for (final name in [
          'short-description',
          'full-description',
          'whats-new',
        ]) {
          final text = read(name).toLowerCase();
          for (final word in ['youtube', 'yt-dlp', 'ffmpeg', 'ffprobe']) {
            expect(text, isNot(contains(word)), reason: '$name: $word');
          }
        }
      });

      test('credits the music of the screenshots', () {
        final full = read('full-description');
        expect(full, contains('Kevin MacLeod (incompetech.com)'));
        expect(full, contains('Creative Commons Attribution 4.0'));
        expect(full, contains('Musopen'));
      });
    });
  }
}
