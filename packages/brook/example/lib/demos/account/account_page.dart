import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import 'auth.dart';

/// Only reachable signed in: its `BrookPage` has `redirect: requireSignIn`.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final a = auth.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('demo_account'.tr)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(radius: 36, child: Icon(Icons.person, size: 36)),
            const SizedBox(height: 16),
            Obx(
              () => Text(
                'hello_user'.trParams({'name': a.user.value ?? ''}),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () {
                a.signOut();
                Brook.offAllNamed(Routes.home);
              },
              child: Text('sign_out'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
