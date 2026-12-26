// The path text of an SVG, as OutlineTransition.svg reads it.
import 'dart:ui';

import 'package:brook_nav/src/transitions/svg_path.dart';
import 'package:flutter_test/flutter_test.dart';

/// Points along each part of [path].
List<List<Offset>> points(Path path) => [
  for (final part in path.computeMetrics())
    [
      for (var i = 0; i <= 20; i++)
        part.getTangentForOffset(part.length * i / 20)!.position,
    ],
];

void expectSame(String data, Path expected) {
  final actual = points(parseSvgPath(data)), wanted = points(expected);
  expect(actual.length, wanted.length, reason: data);
  for (var part = 0; part < wanted.length; part++) {
    for (var i = 0; i < wanted[part].length; i++) {
      expect(
        actual[part][i],
        offsetMoreOrLessEquals(wanted[part][i], epsilon: .05),
        reason: '$data: part $part, point $i',
      );
    }
  }
}

void main() {
  test('lines, absolute and relative', () {
    final block = Path()..addRect(const Rect.fromLTRB(10, 20, 40, 60));
    expectSame('M10 20 L40 20 L40 60 L10 60 Z', block);
    expectSame('m10,20 l30,0 l0,40 l-30,0 z', block);
    expectSame('M10 20H40V60H10Z', block);
    expectSame('m10 20h30v40h-30z', block);
    // More points after a move are lines.
    expectSame('M10 20 40 20 40 60 10 60Z', block);
    expectSame('m10 20 30 0 0 40-30 0z', block);
  });

  test('cubic curves, and S mirrors the one before', () {
    final wave = Path()
      ..moveTo(10, 10)
      ..cubicTo(20, 0, 30, 0, 40, 10)
      ..cubicTo(50, 20, 60, 20, 70, 10);
    expectSame('M10 10C20 0 30 0 40 10C50 20 60 20 70 10', wave);
    expectSame('M10 10C20 0 30 0 40 10S60 20 70 10', wave);
    expectSame('m10 10c10-10 20-10 30 0s20 10 30 0', wave);
    // Not after a curve: from the point itself.
    expectSame(
      'M10 10L40 10S60 20 70 10',
      Path()
        ..moveTo(10, 10)
        ..lineTo(40, 10)
        ..cubicTo(40, 10, 60, 20, 70, 10),
    );
  });

  test('quadratic curves, and T mirrors the one before', () {
    final wave = Path()
      ..moveTo(10, 10)
      ..quadraticBezierTo(20, 0, 30, 10)
      ..quadraticBezierTo(40, 20, 50, 10)
      ..quadraticBezierTo(60, 0, 70, 10);
    expectSame('M10 10Q20 0 30 10T50 10T70 10', wave);
    expectSame('m10 10q10-10 20 0t20 0 20 0', wave);
  });

  test('arcs, also with the flags written together', () {
    final half = Path()
      ..moveTo(10, 50)
      ..arcToPoint(const Offset(50, 50), radius: const Radius.circular(20));
    expectSame('M10 50A20 20 0 0 1 50 50', half);
    expectSame('m10 50a20 20 0 0140 0', half);
    expect(
      parseSvgPath('M10 50A20 20 0 0 1 50 50').getBounds(),
      rectMoreOrLessEquals(const Rect.fromLTRB(10, 30, 50, 50), epsilon: .1),
    );
    expect(
      parseSvgPath('M10 50A20 20 0 0 0 50 50').getBounds(),
      rectMoreOrLessEquals(const Rect.fromLTRB(10, 50, 50, 70), epsilon: .1),
    );
    expectSame(
      'M10 50A0 20 0 0 1 50 50',
      Path()
        ..moveTo(10, 50)
        ..lineTo(50, 50),
    );
  });

  test('numbers without spaces, with signs and exponents', () {
    expectSame(
      ' M.5.5L1e1-2.5,+3.\n4 ',
      Path()
        ..moveTo(.5, .5)
        ..lineTo(10, -2.5)
        ..lineTo(3, 4),
    );
  });

  test('goes on from the start of a closed part', () {
    expectSame(
      'M10 10h20v20zm50 0h20v20z',
      Path()
        ..addPolygon(const [
          Offset(10, 10),
          Offset(30, 10),
          Offset(30, 30),
        ], true)
        ..addPolygon(const [
          Offset(60, 10),
          Offset(80, 10),
          Offset(80, 30),
        ], true),
    );
  });

  test('says where it is wrong', () {
    for (final (data, offset) in const [
      ('', 0),
      ('  ', 2),
      ('<path d="M0 0"/>', 0),
      ('10 10', 0),
      ('L10 10', 0),
      ('M10', 3),
      ('M10 10 L20 x', 11),
      ('M10 10 R20 20', 7),
      ('M10 10Z 20 20', 8),
      ('M0 0A5 5 0 2 1 9 9', 11),
    ]) {
      expect(
        () => parseSvgPath(data),
        throwsA(
          isA<FormatException>().having((e) => e.offset, 'offset', offset),
        ),
        reason: data,
      );
    }
  });
}
