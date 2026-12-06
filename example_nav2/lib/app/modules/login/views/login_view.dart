import 'package:material_ui/material_ui.dart';
import 'package:fluxy/fluxy.dart';

import '../../../../services/auth_service.dart';
import '../../../routes/app_pages.dart';

class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(
              () {
                final isLoggedIn = authService.of(context).isLoggedInValue;
                return Text(
                  'You are currently:'
                  ' ${isLoggedIn ? "Logged In" : "Not Logged In"}'
                  "\nIt's impossible to enter this "
                  "route when you are logged in!",
                );
              },
            ),
            MaterialButton(
              child: const Text(
                'Do LOGIN !!',
                style: TextStyle(color: Colors.blue, fontSize: 20),
              ),
              onPressed: () {
                authService.of(context).login();
                final thenTo = context.params['then'];
                Fluxy.offNamed(thenTo ?? Routes.home);
              },
            ),
          ],
        ),
      ),
    );
  }
}
