# brook_lints example

brook_lints is not a dependency: enable it in the `analysis_options.yaml` at
the top of your project (nested options files cannot enable plugins).

```yaml
plugins:
  brook_lints:
    version: ^3.5.0
    diagnostics:
      brook_discarded_worker: true # the one opt-in rule
```

Restart the Dart analysis server, then code like this is reported:

```dart
class CartController extends BrookController {
  final items = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    items[0]['qty'] = 3; // brook_in_place_edit: does not notify
    // fix: items.patch(0, {'qty': 3});
  }
}
```
