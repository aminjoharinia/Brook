// Imported on purpose next to package:brook: it must not clash (see below).
// ignore: unnecessary_import
import 'dart:ui' show VoidCallback;

import 'package:flutter_test/flutter_test.dart';
import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

// The umbrella package re-exports every Brook package; each package has its
// own tests under packages/*/test.
void main() {
  test('one name from each package is reachable through package:brook', () {
    expect(Brook, isNotNull); // brook_core
    expect(0.obs, isA<RxInt>()); // brook_state
    expect('k'.tr, 'k'); // brook_i18n
    expect('a@b.io'.isEmail, isTrue); // brook_utils
    expect(BrookPage(name: '/', page: () => const SizedBox()).name, '/'); // nav
    expect(ScreenType.values, isNotEmpty); // brook_ui
    expect(Brook.reset, isA<Function>()); // moved into brook_nav
  });

  // An app that imports package:brook next to another library naming
  // VoidCallback (here dart:ui itself) must compile: Brook uses dart:ui's
  // typedef and declares none of its own.
  test('VoidCallback is dart:ui\'s, so it never clashes', () {
    var calls = 0;
    void run(VoidCallback fn) => fn();
    run(() => calls++);
    expect(calls, 1);
  });
}
