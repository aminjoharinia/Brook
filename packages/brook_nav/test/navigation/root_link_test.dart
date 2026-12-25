// A link to the root of the site, scheme and host included, starts the app
// where `/` does.
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<String> open(String link, {bool redirectRoot = true}) async {
    final parser = BrookInformationParser(
      initialRoute: '/home',
      redirectRootToInitialRoute: redirectRoot,
    );
    final uri = await parser.parseRouteInformation(
      RouteInformation(uri: Uri.parse(link)),
    );
    return '$uri';
  }

  test('the root of the site opens initialRoute', () async {
    expect(await open('/'), '/home');
    expect(await open('https://example.com/'), '/home');
    expect(await open('https://example.com'), '/home');
  });

  test('any other address stays as it is', () async {
    for (final link in [
      'https://example.com/item/1',
      'https://example.com/?q=1',
      '/?q=1',
    ]) {
      expect(await open(link), link);
    }
  });

  test('the root stays the root when it is not redirected', () async {
    const link = 'https://example.com/';
    expect(await open(link, redirectRoot: false), link);
  });
}
