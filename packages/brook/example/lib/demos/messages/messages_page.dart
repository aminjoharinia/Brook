import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/settings.dart';
import 'messages.dart';

/// Snackbars, dialogs and sheets: one style for the app, and what happens
/// when the content is long or the theme changes.
class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = messages.of(context);
    // Runs on a change of `taps`, and only for every fifth. The page below is
    // not rebuilt.
    return RxListener(
      c.taps,
      when: (_, taps) => taps % 5 == 0,
      listener: (_, taps) => Brook.snackbar(
        'five_more'.tr,
        'taps_so_far'.trParams({'count': '$taps'}).localDigits(),
      ),
      child: Scaffold(
        appBar: AppBar(title: Text('demo_messages'.tr)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Section('snackbar_style'.tr),
            Obx(
              () => SegmentedButton<SnackbarLook>(
                segments: [
                  for (final look in SnackbarLook.values)
                    ButtonSegment(
                      value: look,
                      label: Text('look_${look.name}'.tr),
                    ),
                ],
                selected: {c.look.value},
                onSelectionChanged: (v) => c.setLook(v.first),
              ),
            ),
            const SizedBox(height: 8),
            _Action(
              icon: Icons.notifications_outlined,
              label: 'show_snackbar'.tr,
              onTap: () => Brook.snackbar('saved'.tr, 'saved_text'.tr),
            ),
            _Action(
              icon: Icons.error_outline,
              label: 'show_error'.tr,
              // What a call names wins over the style.
              onTap: () => Brook.snackbar(
                'no_network'.tr,
                'no_network_text'.tr,
                backgroundColor: Theme.of(context).colorScheme.error,
                colorText: Theme.of(context).colorScheme.onError,
              ),
            ),
            _Section('listener'.tr),
            Obx(
              () => _Action(
                icon: Icons.touch_app_outlined,
                label: 'tap_me'.trParams({
                  'count': '${c.taps.value}',
                }).localDigits(),
                onTap: () => c.taps.value++,
              ),
            ),
            _Section('long_content'.tr),
            _Action(
              icon: Icons.article_outlined,
              label: 'show_terms'.tr,
              onTap: _showTerms,
            ),
            _Action(
              icon: Icons.rate_review_outlined,
              label: 'show_form'.tr,
              onTap: () => _showForm(context),
            ),
            _Section('theme'.tr),
            _Action(
              icon: Icons.palette_outlined,
              label: 'show_sheet'.tr,
              onTap: () => Brook.bottomSheet<void>(const _ThemeSheet()),
            ),
          ],
        ),
      ),
    );
  }

  /// The text scrolls, the buttons stay.
  void _showTerms() => Brook.defaultDialog<void>(
    title: 'terms'.tr,
    content: Text(
      [for (var i = 1; i <= 25; i++) '$i. ${'terms_text'.tr}'].join('\n\n'),
    ),
    textConfirm: 'accept'.tr,
    textCancel: 'cancel'.tr,
    onConfirm: () {
      Brook.closeDialog<void>();
      Brook.snackbar('saved'.tr, 'terms_accepted'.tr);
    },
  );

  /// A form that scrolls when it does not fit, above the keyboard too.
  void _showForm(BuildContext context) {
    final form = GlobalKey<FormState>();
    late final SnackbarController snackbar;
    snackbar = Brook.rawSnackbar(
      duration: null, // stays until it is sent or swiped away
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      snackPosition: SnackPosition.bottom,
      margin: const EdgeInsets.all(8),
      userInputForm: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 8; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: TextFormField(
                  decoration: InputDecoration(
                    labelText: 'question'.trParams({
                      'count': '$i',
                    }).localDigits(),
                  ),
                  // Only the first is needed.
                  validator: (text) =>
                      i == 1 && text!.trim().isEmpty ? 'needed'.tr : null,
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => snackbar.close(),
                  child: Text('cancel'.tr),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    if (!form.currentState!.validate()) return;
                    await snackbar.close();
                    Brook.snackbar('saved'.tr, 'thanks'.tr);
                  },
                  child: Text('send'.tr),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Changes the theme while it is open, and changes with it.
class _ThemeSheet extends StatelessWidget {
  const _ThemeSheet();

  @override
  Widget build(BuildContext context) {
    final s = settings.of(context);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'sheet_text'.tr,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Obx(
                () => SegmentedButton<ThemeMode>(
                  segments: [
                    for (final m in ThemeMode.values)
                      ButtonSegment(
                        value: m,
                        label: Text('theme_${m.name}'.tr),
                      ),
                  ],
                  selected: {s.themeMode.value},
                  onSelectionChanged: (v) => s.setThemeMode(v.first),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(leading: Icon(icon), title: Text(label), onTap: onTap),
  );
}
