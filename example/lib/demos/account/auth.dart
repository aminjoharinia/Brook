import 'dart:async';

import 'package:fluxy/fluxy.dart';

import '../../app/routes.dart';

/// App-wide sign-in state.
class AuthController extends FluxyController {
  final user = RxnString();

  bool get signedIn => user.value != null;

  Future<void> signIn(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    user.value = name.trim().isEmpty ? 'Guest' : name.trim();
  }

  void signOut() => user.value = null;
}

final auth = Dep(() => AuthController());

/// A page redirect: signed-out visitors go to the login page, which sends
/// them back to where they were going.
FutureOr<String?> requireSignIn(NavRequest request) => auth().signedIn
    ? null
    : '${Routes.login}?then=${Uri.encodeComponent(request.location)}';
