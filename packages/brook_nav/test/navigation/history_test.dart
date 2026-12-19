// Browser history: each entry carries which page of the stack it is, and
// routingCallback reports what's on screen once the navigator has changed.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

Widget app({ValueChanged<Routing?>? routingCallback}) => BrookApp(
  getPages: [
    BrookPage(
      name: '/',
      page: () => const Scaffold(body: Text('root')),
    ),
    BrookPage(
      name: '/a',
      page: () => const Scaffold(body: Text('a')),
    ),
    BrookPage(
      name: '/b',
      page: () => const Scaffold(body: Text('b')),
    ),
  ],
  routingCallback: routingCallback,
);

List<String> locations() => [
  for (final e in Brook.rootController.rootDelegate.stack.entries) e.location,
];

/// The route information the router reported to the platform.
List<Map<Object?, Object?>> recordReports(WidgetTester t) {
  final reports = <Map<Object?, Object?>>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.navigation,
    (call) async {
      if (call.method == 'routeInformationUpdated') {
        reports.add(call.arguments as Map<Object?, Object?>);
      }
      return null;
    },
  );
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      null,
    ),
  );
  return reports;
}

/// What the browser sends on back / forward: an address and its state.
Future<void> browserGoesTo(
  WidgetTester t,
  String location,
  Object? state,
) async {
  await t.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {
        'location': location,
        'state': state,
      }),
    ),
    (_) {},
  );
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => Brook.reset());

  group('browser history', () {
    testWidgets('each report carries the entry it is', (t) async {
      final reports = recordReports(t);
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(reports.last['uri'], '/a');
      expect(reports.last['replace'], isFalse);
      final state = reports.last['state'];
      expect(state, isA<Map<Object?, Object?>>());
      expect((state! as Map<Object?, Object?>)['brook'], isA<String>());
      expect(state, isNot(reports.first['state']));
    });

    testWidgets('a page pushed at the same address adds a history entry', (
      t,
    ) async {
      final reports = recordReports(t);
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      final count = reports.length;
      Brook.toNamed('/a', preventDuplicates: false);
      await t.pumpAndSettle();
      expect(locations(), ['/', '/a', '/a']);
      expect(reports.length, count + 1);
      expect(reports.last['replace'], isFalse);
      expect(reports.last['state'], isNot(reports[count - 1]['state']));
    });

    testWidgets('browser back finds the entry, not the last one at the '
        'address', (t) async {
      final reports = recordReports(t);
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      final first = Brook.toNamed('/a');
      await t.pumpAndSettle();
      final firstState = reports.last['state'];
      final second = Brook.toNamed('/a', preventDuplicates: false);
      await t.pumpAndSettle();
      expect(locations(), ['/', '/a', '/a']);

      await browserGoesTo(t, '/a', firstState);
      expect(locations(), ['/', '/a']);
      expect(await second, isNull);
      // The report for a platform change replaces the browser's entry.
      expect(reports.last['replace'], isTrue);
      expect(reports.last['state'], firstState);
      first?.ignore();
    });

    testWidgets('back past a page between two at the same address', (t) async {
      final reports = recordReports(t);
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      final first = Brook.toNamed('/a');
      await t.pumpAndSettle();
      final aState = reports.last['state'];
      final b = Brook.toNamed('/b');
      await t.pumpAndSettle();
      final bState = reports.last['state'];
      Brook.toNamed('/a', preventDuplicates: false);
      await t.pumpAndSettle();
      expect(locations(), ['/', '/a', '/b', '/a']);

      await browserGoesTo(t, '/b', bState);
      expect(locations(), ['/', '/a', '/b']);
      await browserGoesTo(t, '/a', aState);
      expect(locations(), ['/', '/a']);
      expect(await b, isNull);
      first?.ignore();
    });

    testWidgets('a state from another run falls back to the address', (
      t,
    ) async {
      recordReports(t);
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      Brook.toNamed('/b');
      await t.pumpAndSettle();
      await browserGoesTo(t, '/a', {'brook': 'old:1'});
      expect(locations(), ['/', '/a']);
      await browserGoesTo(t, '/b', null);
      expect(locations(), ['/', '/a', '/b']);
    });
  });

  group('routingCallback', () {
    testWidgets('reports the route on top once the navigator changed', (
      t,
    ) async {
      final seen = <Routing>[];
      await t.pumpWidget(app(routingCallback: (r) => seen.add(r!)));
      await t.pumpAndSettle();
      seen.clear();

      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(seen, hasLength(1));
      expect(seen.last.current, '/a');
      expect(seen.last.route?.settings.name, '/a');
      expect(seen.last.isBack, isFalse);

      Brook.dialog(const Text('d'));
      await t.pumpAndSettle();
      expect(seen, hasLength(2));
      expect(seen.last.isDialog, isTrue);
      expect(seen.last.route, isA<PopupRoute<dynamic>>());

      Brook.back();
      await t.pumpAndSettle();
      expect(seen, hasLength(3));
      expect(seen.last.isDialog, isFalse);
      expect(seen.last.isBack, isTrue);
      expect(seen.last.route?.settings.name, '/a');

      Brook.back();
      await t.pumpAndSettle();
      expect(seen, hasLength(4));
      expect(seen.last.current, '/');
      expect(seen.last.isBack, isTrue);
      expect(seen.last.route?.settings.name, '/');

      // Back on the last page changes nothing: no report.
      Brook.back();
      await t.pumpAndSettle();
      expect(seen, hasLength(4));
    });

    testWidgets('a page and the dialogs closed with it make one report', (
      t,
    ) async {
      final seen = <Routing>[];
      await t.pumpWidget(app(routingCallback: (r) => seen.add(r!)));
      await t.pumpAndSettle();
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      Brook.dialog(const Text('d'));
      await t.pumpAndSettle();
      seen.clear();
      Brook.closeAllDialogs();
      Brook.offAllNamed('/b');
      await t.pumpAndSettle();
      expect(seen, hasLength(1));
      expect(seen.single.current, '/b');
      expect(seen.single.isDialog, isFalse);
      expect(seen.single.route?.settings.name, '/b');
    });
  });
}
