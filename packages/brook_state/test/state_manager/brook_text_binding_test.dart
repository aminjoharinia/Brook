import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> endStep() => Future<void>.delayed(Duration.zero);

class _Row {
  const _Row(this.qty);
  final num qty;
  _Row copyWith({num? qty}) => _Row(qty ?? this.qty);
}

String _amount(num n) {
  final digits = n.toInt().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

num _parseAmount(String text) => num.parse(text.replaceAll(',', ''));

class _FormController extends BrookController {
  final note = ''.obs;
  final field = TextEditingController();
  late TextBinding<String> binding;

  @override
  void onInit() {
    super.onInit();
    binding = note.bindText(field);
  }
}

final form = Dep(() => _FormController());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(Brook.resetInstance);

  test('typing writes the Rx; a change elsewhere shows in the field', () {
    final note = 'hi'.obs;
    final field = TextEditingController();
    final binding = note.bindText(field);
    expect(field.text, 'hi', reason: 'filled from the Rx');

    field.text = 'hello';
    expect(note.value, 'hello');

    note.value = 'reset';
    expect(field.text, 'reset');
    expect(field.selection, const TextSelection.collapsed(offset: 5));
    binding.dispose();
  });

  test('an undo shows in the field', () async {
    final note = ''.obs;
    final field = TextEditingController();
    final history = note.withHistory();
    final binding = note.bindText(field);

    field.text = 'draft';
    await endStep();
    history.undo();
    expect(field.text, '');
    history.redo();
    expect(field.text, 'draft');
    binding.dispose();
  });

  test('format / parse: text that means the value is left alone', () {
    final price = 1000.obs;
    final field = TextEditingController();
    final binding = price.bindText(field,
        format: (n) => _amount(n), parse: (t) => _parseAmount(t).toInt());
    expect(field.text, '1,000');

    field.value = const TextEditingValue(
        text: '1000', selection: TextSelection.collapsed(offset: 2));
    expect(field.text, '1000', reason: 'means 1000 already: not rewritten');
    expect(field.selection.baseOffset, 2, reason: 'cursor kept');

    field.text = '25,00';
    expect(price.value, 2500);

    field.text = '25,0x'; // not a number: the value keeps its last good state
    expect(price.value, 2500);
    expect(field.text, '25,0x');
    binding.dispose();
  });

  test('TextBinding over a field of a list row', () async {
    final rows = <_Row>[const _Row(1)].obs;
    final field = TextEditingController();
    final history = rows.withHistory();
    final binding = TextBinding<num>(
      field,
      read: () => rows[0].qty,
      write: (qty) => rows[0] = rows.peek[0].copyWith(qty: qty),
      format: _amount,
      parse: _parseAmount,
    );
    expect(field.text, '1');

    field.text = '2,500';
    expect(rows[0].qty, 2500);
    await endStep();

    history.undo();
    expect(field.text, '1');
    binding.dispose();
  });

  test('dispose stops it; the controller stays usable', () {
    final note = ''.obs;
    final field = TextEditingController();
    final binding = note.bindText(field);
    binding.dispose();
    field.text = 'x';
    expect(note.value, '');
    note.value = 'y';
    expect(field.text, 'x');
    binding.dispose(); // twice is fine
  });

  test('made in onInit, it is disposed with the controller', () {
    final c = form();
    c.field.text = 'a';
    expect(c.note.value, 'a');
    form.delete();
    c.field.text = 'b';
    expect(c.note.peek, 'a');
  });
}
