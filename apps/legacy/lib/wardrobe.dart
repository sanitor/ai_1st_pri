import 'dart:convert';
import 'dart:math';
import 'doll.dart';
import 'session.dart';

enum StylePart {
  shirt(7),
  pants(4),
  shoes(2),
  hair(4),
  face(3),
  tint(6),
  eyes(6),
  size(3),
  gap(3),
  brow(4),
  mouth(4),
  cheeks(4),
  glasses(5);

  const StylePart(this.count);
  final int count;
  bool get uniform => this == shirt || this == pants || this == shoes;

  int defaultFor(SessionSnapshot seat) {
    if (uniform) return 1;
    if (this != hair) return 0;
    return switch (seat.agent.agentType) {
      'codex' => 1,
      'omp' => 0,
      _ => 2,
    };
  }
}

class Wardrobe {
  const Wardrobe([this._styles = const {}]);
  static const key = 'classroomWardrobe.v1';
  final Map<String, Map<String, int>> _styles;

  factory Wardrobe.decode(Object? raw) {
    if (raw is! String) return const Wardrobe();
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic>) return const Wardrobe();
      final parsed = <String, Map<String, int>>{};
      for (final entry in value.entries) {
        final style = entry.value;
        if (style is! Map) continue;
        for (final part in StylePart.values) {
          var index = style[part.name];
          // Preserve the base cut for saved ponytails from the preview.
          if (part == StylePart.hair && index is int) {
            index = switch (index) {
              4 => 1,
              5 => 0,
              _ => index,
            };
          }
          if (index is int && index >= 0 && index < part.count) {
            (parsed[entry.key] ??= {})[part.name] = index;
          }
        }
      }
      return Wardrobe(parsed);
    } on FormatException {
      return const Wardrobe();
    }
  }

  String encode() => jsonEncode(_styles);
  String _scope(SessionSnapshot seat, bool uniform) =>
      uniform ? 'project/${seat.projectId}' : 'agent/${seat.id}';

  int choice(SessionSnapshot seat, StylePart part) =>
      _styles[_scope(seat, part.uniform)]?[part.name] ?? part.defaultFor(seat);

  Outfit outfit(SessionSnapshot seat) => (
    shirt: choice(seat, StylePart.shirt),
    pants: choice(seat, StylePart.pants),
    shoes: choice(seat, StylePart.shoes),
    hair: choice(seat, StylePart.hair),
    face: choice(seat, StylePart.face),
    details: (
      tint: choice(seat, StylePart.tint),
      eyes: choice(seat, StylePart.eyes),
      size: choice(seat, StylePart.size),
      gap: choice(seat, StylePart.gap),
      brow: choice(seat, StylePart.brow),
      mouth: choice(seat, StylePart.mouth),
      cheeks: choice(seat, StylePart.cheeks),
      glasses: choice(seat, StylePart.glasses),
    ),
  );

  // An existing scope may be a sparse manual selection from an older version.
  // Leave its implicit defaults intact and only draw for brand new scopes.
  Wardrobe initialize(Iterable<SessionSnapshot> seats, Random random) {
    final additions = <String, Map<String, int>>{};
    for (final seat in seats) {
      for (final uniform in [true, false]) {
        final scope = _scope(seat, uniform);
        if (_styles.containsKey(scope) || additions.containsKey(scope)) {
          continue;
        }
        additions[scope] = {
          for (final part in StylePart.values)
            if (part.uniform == uniform)
              part.name: part == StylePart.glasses && !random.nextBool()
                  ? 0
                  : random.nextInt(part.count),
        };
      }
    }
    return additions.isEmpty ? this : Wardrobe({..._styles, ...additions});
  }

  Wardrobe select(SessionSnapshot seat, StylePart part, int index) {
    RangeError.checkValueInInterval(index, 0, part.count - 1);
    final scope = _scope(seat, part.uniform);
    return Wardrobe({
      ..._styles,
      scope: {...?_styles[scope], part.name: index},
    });
  }

  Wardrobe reset(SessionSnapshot seat, {required bool uniform}) => Wardrobe({
    ..._styles,
    _scope(seat, uniform): {
      for (final part in StylePart.values)
        if (part.uniform == uniform) part.name: part.defaultFor(seat),
    },
  });
}
