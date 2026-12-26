import 'dart:ui';

/// The [Path] of the `d="..."` text of an SVG `<path>`.
///
/// Throws a [FormatException] that shows the place when [data] is not that.
Path parseSvgPath(String data, {bool evenOdd = false}) =>
    _SvgPathReader(data, evenOdd).read();

class _SvgPathReader {
  _SvgPathReader(this.data, bool evenOdd)
    : path = Path()
        ..fillType = evenOdd ? PathFillType.evenOdd : PathFillType.nonZero;

  final String data;
  final Path path;

  static final _separators = RegExp(r'[\s,]*');
  static final _command = RegExp('[MmLlHhVvCcSsQqTtAaZz]');
  static final _number = RegExp(r'[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?');
  static final _flag = RegExp('[01]');

  int at = 0;
  Offset current = Offset.zero;
  Offset start = Offset.zero;

  /// The last control point of the curve before, which `S` and `T` mirror.
  Offset? cubicControl;
  Offset? quadraticControl;

  Never fail(String message) => throw FormatException(
    'Not the path of an SVG: $message. '
    'Pass only the text in the d="..." of its <path>',
    data,
    at,
  );

  void skip() => at = _separators.matchAsPrefix(data, at)!.end;

  String? next(RegExp token) {
    skip();
    final match = token.matchAsPrefix(data, at);
    if (match == null) return null;
    at = match.end;
    return match[0];
  }

  double number() => double.parse(next(_number) ?? fail('expected a number'));

  /// `0` or `1`, which may stand right before the next number: `a1 1 0 011 1`.
  bool flag() => (next(_flag) ?? fail('expected 0 or 1')) == '1';

  bool get hasNumber {
    skip();
    return _number.matchAsPrefix(data, at) != null;
  }

  Path read() {
    skip();
    if (!data.startsWith(RegExp('[Mm]'), at)) fail('it starts with an M');
    while (true) {
      skip();
      if (at == data.length) return path;
      var command = next(_command) ?? fail('expected a command');
      // Numbers go on with the command before them.
      do {
        segment(command);
        if (command == 'M') command = 'L';
        if (command == 'm') command = 'l';
      } while (command.toUpperCase() != 'Z' && hasNumber);
    }
  }

  void segment(String command) {
    final upper = command.toUpperCase();
    final from = command == upper ? Offset.zero : current;
    Offset point() {
      final x = number();
      return from + Offset(x, number());
    }

    Offset mirrored(Offset? control) =>
        control == null ? current : current * 2 - control;

    Offset? cubic, quadratic;
    switch (upper) {
      case 'M':
        start = current = point();
        path.moveTo(current.dx, current.dy);
      case 'L':
        line(point());
      case 'H':
        line(Offset(from.dx + number(), current.dy));
      case 'V':
        line(Offset(current.dx, from.dy + number()));
      case 'C' || 'S':
        final first = upper == 'C' ? point() : mirrored(cubicControl);
        cubic = point();
        current = point();
        path.cubicTo(
          first.dx,
          first.dy,
          cubic.dx,
          cubic.dy,
          current.dx,
          current.dy,
        );
      case 'Q' || 'T':
        quadratic = upper == 'Q' ? point() : mirrored(quadraticControl);
        current = point();
        path.quadraticBezierTo(
          quadratic.dx,
          quadratic.dy,
          current.dx,
          current.dy,
        );
      case 'A':
        final radius = Radius.elliptical(number().abs(), number().abs());
        final rotation = number();
        final largeArc = flag();
        final clockwise = flag();
        final to = point();
        if (radius.x == 0 || radius.y == 0) {
          line(to);
        } else {
          current = to;
          path.arcToPoint(
            to,
            radius: radius,
            rotation: rotation,
            largeArc: largeArc,
            clockwise: clockwise,
          );
        }
      case 'Z':
        path.close();
        current = start;
    }
    cubicControl = cubic;
    quadraticControl = quadratic;
  }

  void line(Offset to) {
    current = to;
    path.lineTo(to.dx, to.dy);
  }
}
