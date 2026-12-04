import 'package:ka7_core/ka7_core.dart';
import 'package:test/test.dart';

void main() {
  test('no option means the GitHub build', () {
    expect(Distribution.parse(''), Distribution.github);
  });

  test('reads github and store, whatever the case and spaces', () {
    expect(Distribution.parse('github'), Distribution.github);
    expect(Distribution.parse('store'), Distribution.store);
    expect(Distribution.parse(' Store '), Distribution.store);
  });

  test('refuses any other value', () {
    expect(() => Distribution.parse('stor'), throwsArgumentError);
    expect(() => Distribution.parse('uptodown'), throwsArgumentError);
  });

  test('only the GitHub build looks for updates', () {
    expect(Distribution.github.checksUpdates, isTrue);
    expect(Distribution.store.checksUpdates, isFalse);
  });
}
