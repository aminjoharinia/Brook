import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

/// The page names on the root delegate's stack, bottom first.
List<String?> stackNames() =>
    Brook.rootController.rootDelegate.stack.entries.map((e) => e.name).toList();
