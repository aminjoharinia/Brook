import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> endStep() => Future<void>.delayed(Duration.zero);

class _Row {
  const _Row(this.qty, {this.id = '', this.name = ''});
  final String id;
  final num qty;
  final String name;
  _Row copyWith({num? qty, String? name}) =>
      _Row(qty ?? this.qty, id: id, name: name ?? this.name);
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
    final binding = price.bindText(
      field,
      format: (n) => _amount(n),
      parse: (t) => _parseAmount(t).toInt(),
    );
    expect(field.text, '1,000');

    field.value = const TextEditingValue(
      text: '1000',
      selection: TextSelection.collapsed(offset: 2),
    );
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

  group('bindRowText', () {
    TextBinding<num> qtyOf(
      RxList<_Row> rows,
      String id,
      TextEditingController field,
    ) => rows.bindRowText<String, num>(
      field,
      key: id,
      keyOf: (r) => r.id,
      read: (r) => r.qty,
      update: (r, qty) => r.copyWith(qty: qty),
      format: _amount,
      parse: _parseAmount,
    );

    test('follows its row when rows above it come and go', () async {
      final rows = <_Row>[const _Row(1, id: 'a'), const _Row(2, id: 'b')].obs;
      final field = TextEditingController();
      final binding = qtyOf(rows, 'b', field);
      expect(field.text, '2');

      rows.removeAt(0);
      field.text = '5';
      expect(rows.single.qty, 5, reason: 'b, now at 0, got it');

      rows.insert(0, const _Row(9, id: 'z'));
      field.text = '6';
      expect(rows[0].qty, 9);
      expect(rows[1].qty, 6);
      binding.dispose();
    });

    test(
      'a removed row is left alone; undone back, it shows its value',
      () async {
        final rows = <_Row>[const _Row(1, id: 'a'), const _Row(2, id: 'b')].obs;
        final history = rows.withHistory();
        final field = TextEditingController();
        final binding = qtyOf(rows, 'b', field);
        field.text = '7';
        await endStep();
        rows.removeAt(1);
        await endStep();

        field.text = '8'; // typing in a field whose row is gone
        expect(rows.map((r) => r.qty), [1], reason: 'nothing written');

        history.undo(); // the row is back, with 7
        expect(field.text, '7');
        history.undo(); // before typing 7
        expect(field.text, '2');
        binding.dispose();
      },
    );

    test('an edit of another row leaves this field\'s text alone', () async {
      final rows = <_Row>[const _Row(1, id: 'a'), const _Row(2, id: 'b')].obs;
      final field = TextEditingController();
      final binding = qtyOf(rows, 'a', field);
      field.text = '1,'; // half typed: not a number yet
      rows[1] = rows.peek[1].copyWith(qty: 3);
      expect(field.text, '1,');
      binding.dispose();
    });

    test('with neither update nor write it only shows the row', () async {
      final rows = <_Row>[const _Row(1, id: 'a', name: 'tea')].obs;
      final history = rows.withHistory();
      final field = TextEditingController();
      final binding = rows.bindRowText<String, String>(
        field,
        key: 'a',
        keyOf: (r) => r.id,
        read: (r) => r.name,
      );
      expect(field.text, 'tea');
      field.text = 'mi'; // a search, typed: written nowhere
      expect(rows[0].name, 'tea');
      rows[0] = rows.peek[0].copyWith(qty: 4); // another field of the row
      expect(field.text, 'mi', reason: 'its value did not change');
      await endStep();
      rows[0] = rows.peek[0].copyWith(name: 'milk');
      expect(field.text, 'milk');
      await endStep();
      history.undo();
      expect(field.text, 'tea');
      binding.dispose();
    });

    test('an edit of one row runs that row\'s bindings only', () {
      final rows = <_Row>[for (var i = 0; i < 50; i++) _Row(i, id: 'r$i')].obs;
      var reads = 0;
      final bindings = [
        for (var i = 0; i < 50; i++)
          rows.bindRowText<String, num>(
            TextEditingController(),
            key: 'r$i',
            keyOf: (r) => r.id,
            read: (r) {
              reads++;
              return r.qty;
            },
            parse: num.parse,
          ),
      ];
      reads = 0;
      rows[20] = rows.peek[20].copyWith(qty: 99);
      expect(reads, 1);
      rows.add(const _Row(7, id: 'new'));
      expect(reads, 1, reason: 'no row changed, none removed');
      for (final b in bindings) {
        b.dispose();
      }
    });

    test('a row that moved still follows its edits', () {
      final rows = <_Row>[const _Row(1, id: 'a'), const _Row(2, id: 'b')].obs;
      final field = TextEditingController();
      final binding = qtyOf(rows, 'b', field);
      rows.removeAt(0); // b moves to 0, the same object
      rows[0] = rows.peek[0].copyWith(qty: 5);
      expect(field.text, '5');
      field.text = '6';
      expect(rows[0].qty, 6);
      binding.dispose();
    });

    test('the list is listened to while a row binding lives', () {
      final rows = <_Row>[const _Row(1, id: 'a')].obs;
      final before = rows.listenersLength;
      final one = qtyOf(rows, 'a', TextEditingController());
      final two = qtyOf(rows, 'a', TextEditingController());
      expect(rows.listenersLength, before + 1, reason: 'one listener for both');
      one.dispose();
      two.dispose();
      expect(rows.listenersLength, before);
    });

    test('typed while its row is out, the same row put back in one batch', () {
      final rows = <_Row>[const _Row(1, id: 'a'), const _Row(2, id: 'b')].obs;
      final field = TextEditingController();
      final binding = qtyOf(rows, 'a', field);
      final a = rows.peek[0];
      Brook.batch(() {
        rows.removeAt(0);
        field.text = '9';
        rows.insert(0, a);
      });
      expect(field.text, '1', reason: 'the row\'s value, not the lost text');
      field.text = '7';
      expect(rows[0].qty, 7);
      binding.dispose();
    });

    test('typing in a batch compares with the row as it is now', () {
      final rows = <_Row>[const _Row(1, id: 'a')].obs;
      final field = TextEditingController();
      final binding = qtyOf(rows, 'a', field);
      Brook.batch(() {
        rows[0] = rows.peek[0].copyWith(qty: 3);
        field.text = '1.0'; // what the row held before the batch
      });
      expect(rows[0].qty, 1);
      binding.dispose();
    });

    test('a binding disposed in a batch leaves the others working', () {
      final rows = <_Row>[const _Row(1, id: 'a')].obs;
      final before = rows.listenersLength;
      final f1 = TextEditingController(), f2 = TextEditingController();
      final one = qtyOf(rows, 'a', f1), two = qtyOf(rows, 'a', f2);
      Brook.batch(() {
        rows[0] = rows.peek[0].copyWith(qty: 3);
        f1.text = '4';
        one.dispose();
      });
      expect(f2.text, '4');
      rows[0] = rows.peek[0].copyWith(qty: 8);
      expect(f2.text, '8');
      two.dispose();
      expect(rows.listenersLength, before);
    });

    test('bindings made through differently typed views of one list', () {
      final rows = <_Row>[const _Row(1, id: 'a')].obs;
      final RxList<Object> view = rows;
      final shown = TextEditingController(), field = TextEditingController();
      final one = view.bindRowText<String, num>(
        shown,
        key: 'a',
        keyOf: (r) => (r as _Row).id,
        read: (r) => (r as _Row).qty,
        parse: num.parse,
      );
      final two = qtyOf(rows, 'a', field);
      field.text = '5';
      expect(shown.text, '5');
      one.dispose();
      two.dispose();
    });

    test('write: stores it yourself, with the row as it is now', () {
      final rows = <_Row>[const _Row(1, id: 'a')].obs;
      final field = TextEditingController();
      final seen = <(String, num)>[];
      final binding = rows.bindRowText<String, num>(
        field,
        key: 'a',
        keyOf: (r) => r.id,
        read: (r) => r.qty,
        write: (r, qty) => seen.add((r.id, qty)),
        parse: num.parse,
      );
      field.text = '3';
      expect(seen, [('a', 3)]);
      expect(rows[0].qty, 1, reason: 'not stored by the binding');
      binding.dispose();
    });
  });

  test('a field is rewritten only when its value changes', () {
    final price = Rx<num>(10);
    final other = 0.obs;
    final field = TextEditingController();
    final binding = TextBinding<num>(
      field,
      read: () {
        other.value; // also read: a change of it runs the binding
        return price.value;
      },
      write: (p) => price.value = p,
      parse: _parseAmount,
    );
    field.text = '1,0x'; // not a value
    other.value = 1;
    expect(field.text, '1,0x', reason: 'the price did not change');
    price.value = 12;
    expect(field.text, '12');
    binding.dispose();
  });
}
