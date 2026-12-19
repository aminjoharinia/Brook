import 'package:brook_core/brook_core.dart';
import 'package:brook_i18n/brook_i18n.dart';
import 'package:brook_state/brook_state.dart';
import 'package:flutter/widgets.dart';

class Messages extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    'en_US': {'save': 'Save', 'hello': 'Hello @name'},
    'fa_IR': {'save': 'ذخیره', 'hello': 'سلام @name'},
  };
}

class Greeting extends StatelessWidget {
  const Greeting({super.key});

  @override
  Widget build(BuildContext context) {
    // `.tr` is reactive inside Obx: it rebuilds when the locale changes.
    return Obx(() => Text('hello'.trParams({'name': 'Sara'})));
  }
}

void main() {
  Brook.addTranslations(Messages().keys);
  Brook.locale = const Locale('en', 'US');
  runApp(
    const Directionality(textDirection: TextDirection.ltr, child: Greeting()),
  );
}
