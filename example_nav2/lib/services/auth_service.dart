import 'package:fluxy/fluxy.dart';

class AuthService extends FluxyService {
  /// Mocks a login process
  final isLoggedIn = false.obs;
  bool get isLoggedInValue => isLoggedIn.value;

  void login() {
    isLoggedIn.value = true;
  }

  void logout() {
    isLoggedIn.value = false;
  }
}

/// App-wide: built on first use, kept until `Fluxy.reset()`.
final authService = Dep(() => AuthService());
