import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('added parameters keep the repeated values of the query', () {
    Map<String, List<String>> query(Map<String, String> parameters) =>
        Uri.parse(BrookDelegate.withQuery('/s?tag=a&tag=b&q=old', parameters))
            .queryParametersAll;

    expect(query({'page': '2'}), {
      'tag': ['a', 'b'],
      'q': ['old'],
      'page': ['2'],
    });
    // One of the same name replaces them all.
    expect(query({'tag': 'c'}), {
      'tag': ['c'],
      'q': ['old'],
    });
  });
}
