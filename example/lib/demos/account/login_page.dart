import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import 'auth.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _name = TextEditingController();

  /// Signing in is a command: its status shows a spinner, and a second tap
  /// while it runs does nothing.
  late final _signIn = RxCommand(() async {
    await auth().signIn(_name.text);
    Fluxy.offNamed(Fluxy.parameters['then'] ?? Routes.account);
  });

  @override
  void dispose() {
    _name.dispose();
    _signIn.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('sign_in'.tr)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('sign_in_needed'.tr, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('name'),
                  controller: _name,
                  decoration: InputDecoration(labelText: 'your_name'.tr),
                  onSubmitted: (_) => _signIn.run(),
                ),
                const SizedBox(height: 16),
                Obx(
                  () => FilledButton(
                    onPressed: _signIn.isRunning ? null : _signIn.run,
                    child: _signIn.isRunning
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('sign_in'.tr),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
