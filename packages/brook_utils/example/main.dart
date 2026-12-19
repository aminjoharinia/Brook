// ignore_for_file: avoid_print

import 'package:brook_utils/brook_utils.dart';

Future<void> main() async {
  print('a@b.com'.isEmail); // true
  print('12x'.isNumericOnly); // false
  print('hello world'.camelCase); // helloWorld
  print(3.14159.toPrecision(2)); // 3.14

  await 300.ms.delay();
  print('${2.seconds.inMilliseconds} ms'); // 2000 ms
}
