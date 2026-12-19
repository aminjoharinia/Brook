// ignore_for_file: avoid_print

import 'package:brook_core/brook_core.dart';

Future<void> main() async {
  // Jobs run one after the other, in the order they were added.
  final queue = BrookQueue();
  final first = queue.add(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return 'first';
  });
  final second = queue.add(() => 'second');

  print(await first); // first
  print(await second); // second
}
