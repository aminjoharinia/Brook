import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

void main() {
  test('Parse Page with children', () {
    final testParams = {'hi': 'value'};
    final pageTree = BrookPage(
      name: '/city',
      page: () => Container(),
      children: [
        BrookPage(
          name: '/home',
          page: () => Container(),
          transition: Transition.rightToLeftWithFade,
          children: [
            BrookPage(
              name: '/bed-room',
              transition: Transition.size,
              page: () => Container(),
            ),
            BrookPage(
              name: '/living-room',
              transition: Transition.topLevel,
              page: () => Container(),
            ),
          ],
        ),
        BrookPage(
          name: '/work',
          transition: Transition.upToDown,
          page: () => Container(),
          children: [
            BrookPage(
              name: '/office',
              transition: Transition.zoom,
              page: () => Container(),
              children: [
                BrookPage(
                  name: '/pen',
                  transition: Transition.cupertino,
                  page: () => Container(),
                  parameters: testParams,
                ),
                BrookPage(
                  name: '/paper',
                  page: () => Container(),
                  transition: Transition.downToUp,
                ),
              ],
            ),
            BrookPage(
              name: '/meeting-room',
              transition: Transition.fade,
              page: () => Container(),
            ),
          ],
        ),
      ],
    );

    final tree = RouteTable([pageTree]);

    const searchRoute = '/city/work/office/pen';
    final match = tree.match(searchRoute);
    expect(match.page!.name, searchRoute);
    expect(match.patterns, [
      '/city',
      '/city/work',
      '/city/work/office',
      '/city/work/office/pen',
    ]);
    final testRouteParam = match.page!.parameters!;
    for (final tParam in testParams.entries) {
      expect(testRouteParam[tParam.key], tParam.value);
    }
  });

  test('Parse Page without children', () {
    final pageTree = [
      BrookPage(
          name: '/city',
          page: () => Container(),
          transition: Transition.cupertino),
      BrookPage(
          name: '/city/home',
          page: () => Container(),
          transition: Transition.downToUp),
      BrookPage(
          name: '/city/home/bed-room',
          page: () => Container(),
          transition: Transition.fade),
      BrookPage(
          name: '/city/home/living-room',
          page: () => Container(),
          transition: Transition.fadeIn),
      BrookPage(
          name: '/city/work',
          page: () => Container(),
          transition: Transition.leftToRight),
      BrookPage(
          name: '/city/work/office',
          page: () => Container(),
          transition: Transition.leftToRightWithFade),
      BrookPage(
          name: '/city/work/office/pen',
          page: () => Container(),
          transition: Transition.native),
      BrookPage(
          name: '/city/work/office/paper',
          page: () => Container(),
          transition: Transition.noTransition),
      BrookPage(
          name: '/city/work/meeting-room',
          page: () => Container(),
          transition: Transition.rightToLeft),
    ];

    final tree = RouteTable(pageTree);

    const searchRoute = '/city/work/office/pen';
    final match = tree.match(searchRoute);
    expect(match.page!.name, searchRoute);
    expect(match.page!.transition, Transition.native);
  });

  testWidgets(
    'test params from dynamic route',
    (tester) async {
      await tester.pumpWidget(BrookApp(
        initialRoute: '/first/juan',
        getPages: [
          BrookPage(page: () => Container(), name: '/first/:name'),
          BrookPage(page: () => Container(), name: '/second/:id'),
          BrookPage(page: () => Container(), name: '/third'),
          BrookPage(page: () => Container(), name: '/last/:id/:name/profile'),
          BrookPage(page: () => Container(), name: '/first/second/:token')
        ],
      ));

      expect(Brook.parameters['name'], 'juan');

      Brook.toNamed('/second/1234');

      await tester.pumpAndSettle();

      expect(Brook.parameters['id'], '1234');

      Brook.toNamed('/third?name=jonny&job=dev');

      await tester.pumpAndSettle();

      expect(Brook.parameters['name'], 'jonny');
      expect(Brook.parameters['job'], 'dev');

      Brook.toNamed('/last/1234/ana/profile');

      await tester.pumpAndSettle();

      expect(Brook.parameters['id'], '1234');
      expect(Brook.parameters['name'], 'ana');

      Brook.toNamed('/last/1234/ana/profile?job=dev');

      await tester.pumpAndSettle();

      expect(Brook.parameters['id'], '1234');
      expect(Brook.parameters['name'], 'ana');
      expect(Brook.parameters['job'], 'dev');

      Brook.toNamed(
        'https://www.example.com/first/second/fa9662f4-ec3f-11ee-a806-169a3915b383',
      );
      await tester.pumpAndSettle();
      expect(Brook.parameters['token'], 'fa9662f4-ec3f-11ee-a806-169a3915b383');
    },
  );

  testWidgets(
    'params in url by parameters',
    (tester) async {
      await tester.pumpWidget(BrookApp(
        initialRoute: '/first/juan',
        getPages: [
          BrookPage(page: () => Container(), name: '/first/:name'),
          BrookPage(page: () => Container(), name: '/italy'),
        ],
      ));

      // Brook.parameters = ({"varginias": "varginia", "vinis": "viniiss"});
      var parameters = <String, String>{
        "varginias": "varginia",
        "vinis": "viniiss"
      };
      // print("Brook.parameters: ${Brook.parameters}");
      parameters.addAll({"a": "b", "c": "d"});
      Brook.toNamed("/italy", parameters: parameters);

      await tester.pumpAndSettle();
      expect(Brook.parameters['varginias'], 'varginia');
      expect(Brook.parameters['vinis'], 'viniiss');
      expect(Brook.parameters['a'], 'b');
      expect(Brook.parameters['c'], 'd');
    },
  );

  test('copyWith with a new name matches the new pattern', () {
    final page = BrookPage(name: '/user/:id', page: () => Container());
    final copy = page.copyWith(name: '/shop/:item');
    final table = RouteTable([copy]);
    expect(table.match('/shop/42').parameters, {'item': '42'});
    expect(table.match('/user/42').isUnknown, isTrue);
  });

  test('matched pages carry the path key and the parameters', () {
    final table = RouteTable([
      BrookPage(name: '/', page: () => Container()),
      BrookPage(name: '/user/:id', page: () => Container()),
    ]);
    final decoded = table.match('/user/7?tab=a');
    final last = decoded.branch.last;
    expect(last.key, const ValueKey('/user/7'));
    expect(last.name, '/user/7');
    expect(last.parameters, {'id': '7', 'tab': 'a'});
    expect(decoded.branch.first.name, '/');
  });
}
