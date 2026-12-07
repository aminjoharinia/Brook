// The README's quick tour, run as a test so it stays true. Keep in step.
import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class CounterController extends BrookController {
  final count = 0.obs;
  late final doubled = Computed(() => count.value * 2);
  void increment() => count.value++;
}

// Registered by the page's binding, closed when the page leaves.
final counter = Dep(() => CounterController());

class CounterBinding extends Binding {
  @override
  void dependencies() => counter.register();
}

// A route whose arguments are typed: only a String compiles.
const greetRoute = BrookRoute<String>('/greet');

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = counter.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => greetRoute.to('Hello from the counter'),
            child: const Text('Greet'),
          ),
        ],
      ),
      body: Center(child: Obx(() => Text('clicks'.trCount(c.count.value)))),
      floatingActionButton: FloatingActionButton(
        onPressed: c.increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class GreetPage extends StatelessWidget {
  const GreetPage({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(greetRoute.of(context))));
}

Widget app() => BrookApp.router(
  getPages: [
    BrookPage(
      name: '/',
      page: () => const CounterPage(),
      binding: CounterBinding(),
    ),
    BrookPage(name: greetRoute.name, page: () => const GreetPage()),
  ],
  translationsKeys: {
    'en_US': {
      'clicks.zero': 'No clicks yet',
      'clicks.one': '1 click',
      'clicks.other': '@count clicks',
    },
  },
  locale: const Locale('en', 'US'),
);

void main() {
  tearDown(Brook.reset);

  testWidgets('count, then greet through the typed route', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('No clicks yet'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('1 click'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('2 clicks'), findsOneWidget);

    await tester.tap(find.text('Greet'));
    await tester.pumpAndSettle();
    expect(find.text('Hello from the counter'), findsOneWidget);
  });
}
