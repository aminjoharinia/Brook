import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart' show internal;

/// Shapes for the pages many apps have, for `OutlineTransition.icon`. Each is
/// the path text of an SVG, about 100 by 100.
enum OutlineIcon {
  /// A stopwatch.
  timer(
    'M40 3H60V13H40Z'
    'M10 56a40 40 0 0 1 80 0a40 40 0 0 1 -80 0Z',
    hand: 'M54.5 29A4.5 4.5 0 0 0 45.5 29V60A4.5 4.5 0 0 0 54.5 60Z',
  ),

  /// A gear.
  settings(
    'M83 41.8 95.4 42.8 95.4 57.2 83 58.2 79.1 67.5 87.2 77 77 87.2 67.5 79.1 58.2 83 57.2 95.4 42.8 95.4 41.8 83 32.5 79.1 23 87.2 12.8 77 20.9 67.5 17 58.2 4.6 57.2 4.6 42.8 17 41.8 20.9 32.5 12.8 23 23 12.8 32.5 20.9 41.8 17 42.8 4.6 57.2 4.6 58.2 17 67.5 20.9 77 12.8 87.2 23 79.1 32.5Z'
    'M35 50a15 15 0 0 0 30 0a15 15 0 0 0 -30 0Z',
  ),

  /// A person.
  profile(
    'M29 29a21 21 0 0 1 42 0a21 21 0 0 1 -42 0Z'
    'M10 93C10 72 26 57 50 57S90 72 90 93Z',
  ),

  /// A house.
  home('M50 8L96 50H83V92H60V64H40V92H17V50H4Z'),

  /// A magnifier.
  search(
    'M6 40a34 34 0 0 1 68 0a34 34 0 0 1 -68 0Z'
    'M20 40a20 20 0 0 0 40 0a20 20 0 0 0 -40 0Z'
    'M56 66L66 56L95 85L85 95Z',
  ),

  /// A shopping cart.
  cart(
    'M3 10H22L26 24H97L86 66H31L15 20H3Z'
    'M32 82a9 9 0 0 1 18 0a9 9 0 0 1 -18 0Z'
    'M67 82a9 9 0 0 1 18 0a9 9 0 0 1 -18 0Z',
  ),

  /// A heart.
  favorite(
    'M50 92L12 52C-4 34 6 10 28 10C38 10 46 15 50 23C54 15 62 10 72 10C94 10 104 34 88 52Z',
  ),

  /// A speech bubble.
  message(
    'M16 12H84A12 12 0 0 1 96 24V62A12 12 0 0 1 84 74H46L24 94V74H16A12 12 0 0 1 4 62V24A12 12 0 0 1 16 12Z'
    'M22 43a6 6 0 0 0 12 0a6 6 0 0 0 -12 0Z'
    'M44 43a6 6 0 0 0 12 0a6 6 0 0 0 -12 0Z'
    'M66 43a6 6 0 0 0 12 0a6 6 0 0 0 -12 0Z',
  ),

  /// A bell.
  notifications(
    'M50 6A8 8 0 0 1 58 14V16C74 20 80 32 80 48V66L90 78H10L20 66V48C20 32 26 20 42 16V14A8 8 0 0 1 50 6Z'
    'M38 84H62A12 12 0 0 1 38 84Z',
  ),

  /// A camera.
  camera(
    'M34 14H66L74 26H88A8 8 0 0 1 96 34V80A8 8 0 0 1 88 88H12A8 8 0 0 1 4 80V34A8 8 0 0 1 12 26H26Z'
    'M29 56a21 21 0 0 0 42 0a21 21 0 0 0 -42 0Z'
    'M37 56a13 13 0 0 1 26 0a13 13 0 0 1 -26 0Z',
  );

  const OutlineIcon(this._body, {this.hand});

  final String _body;

  /// The hand of a clock, cut out of the rest. It turns around [pivot].
  @internal
  final String? hand;

  /// The middle of the clock's face.
  @internal
  static const pivot = Offset(50, 56);

  /// The icon without its [hand].
  @internal
  String get body => _body;

  /// The text in the `d="..."` of an SVG path.
  String get data => hand == null ? _body : '$_body $hand';
}
