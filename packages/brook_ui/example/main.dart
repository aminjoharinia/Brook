import 'package:brook_ui/brook_ui.dart';
import 'package:flutter/widgets.dart';

class Gallery extends StatelessWidget {
  const Gallery({super.key});

  @override
  Widget build(BuildContext context) {
    // A value per size class; rebuilds when the window is resized.
    final columns = context.responsive(phone: 1, tablet: 2, desktop: 4);
    return ScreenTypeBuilder(
      phone: (context) => Text('phone, $columns column'),
      desktop: (context) => Text('desktop, $columns columns'),
    );
  }
}

void main() => runApp(
  const Directionality(textDirection: TextDirection.ltr, child: Gallery()),
);
