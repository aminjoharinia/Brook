import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/translations.dart';
import 'settings.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = settings.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('demo_settings'.tr)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('language'.tr, style: text.titleMedium),
          const SizedBox(height: 8),
          Obx(
            () => SegmentedButton<Locale>(
              segments: [
                for (final l in AppTranslations.locales)
                  ButtonSegment(
                    value: l,
                    label: Text(AppTranslations.names[l.languageCode]!),
                  ),
              ],
              selected: {s.locale.value},
              onSelectionChanged: (v) => s.setLocale(v.first),
            ),
          ),
          const SizedBox(height: 24),
          Text('theme'.tr, style: text.titleMedium),
          const SizedBox(height: 8),
          Obx(
            () => SegmentedButton<ThemeMode>(
              segments: [
                for (final m in ThemeMode.values)
                  ButtonSegment(value: m, label: Text('theme_${m.name}'.tr)),
              ],
              selected: {s.themeMode.value},
              onSelectionChanged: (v) => s.setThemeMode(v.first),
            ),
          ),
          const SizedBox(height: 32),
          Text('preview'.tr, style: text.titleMedium),
          const SizedBox(height: 8),
          // Plural forms follow each language's rules; digits follow the
          // language too.
          for (final n in [0, 1, 2, 5, 21])
            Text('files'.trCount(n).localDigits()),
        ],
      ),
    );
  }
}
