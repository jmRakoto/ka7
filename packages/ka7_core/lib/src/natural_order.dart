import 'plain_text.dart';

/// As a person sorts names: numbers by value (2 before 10), without case
/// or accents.
int naturalCompare(String a, String b) =>
    comparePieces(naturalPieces(a), naturalPieces(b));

/// Runs of digits and of the rest of [text] made plain, digits as numbers:
/// a key to sort many names by, made once each.
List<Object> naturalPieces(String text) => [
  for (final match in RegExp(r'\d+|\D+').allMatches(plainText(text)))
    switch (int.tryParse(match[0]!)) {
      final number? => number,
      null => match[0]!,
    },
];

int comparePieces(List<Object> a, List<Object> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final order = switch ((a[i], b[i])) {
      (final int x, final int y) => x.compareTo(y),
      (final int _, String _) => -1,
      (String _, final int _) => 1,
      (final x, final y) => (x as String).compareTo(y as String),
    };
    if (order != 0) return order;
  }
  return a.length.compareTo(b.length);
}
