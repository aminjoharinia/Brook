import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(
  BrookApp(
    initialRoute: '/',
    getPages: [
      BrookPage(name: '/', page: () => const Home()),
      BrookPage(name: '/item/:id', page: () => const Item()),
    ],
  ),
);

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => Brook.toNamed('/item/42'),
        child: const Text('Open item 42'),
      ),
    ),
  );
}

class Item extends StatelessWidget {
  const Item({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: Brook.back,
        child: Text('Item ${Brook.parameters['id']}, back'),
      ),
    ),
  );
}
