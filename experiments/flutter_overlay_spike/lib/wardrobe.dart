import 'dart:convert';
import 'doll.dart';
import 'orca_adapter.dart';

enum StylePart {
  shirt('上衣', ['橄榄绿', '浅蓝', '砖红']),
  pants('裤子', ['卡其', '牛仔蓝']),
  shoes('鞋子', ['帆布鞋', '棕皮鞋']),
  hair('发型', ['碎发', '侧分', '短发']),
  face('五官', ['圆眼', '豆豆眼', '红脸颊']);

  const StylePart(this.title, this.choices);
  final String title;
  final List<String> choices;
  bool get uniform => this == shirt || this == pants || this == shoes;

  int defaultFor(OrcaSessionSnapshot seat) {
    if (uniform) return 1;
    if (this == face) return 0;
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
          final index = style[part.name];
          if (index is int && index >= 0 && index < part.choices.length) {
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
  String _scope(OrcaSessionSnapshot seat, bool uniform) =>
      uniform ? 'project/${seat.worktree.projectId}' : 'agent/${seat.id}';

  int choice(OrcaSessionSnapshot seat, StylePart part) =>
      _styles[_scope(seat, part.uniform)]?[part.name] ?? part.defaultFor(seat);

  Outfit outfit(OrcaSessionSnapshot seat) => (
    shirt: choice(seat, StylePart.shirt),
    pants: choice(seat, StylePart.pants),
    shoes: choice(seat, StylePart.shoes),
    hair: choice(seat, StylePart.hair),
    face: choice(seat, StylePart.face),
  );

  Wardrobe select(OrcaSessionSnapshot seat, StylePart part, int index) {
    RangeError.checkValidIndex(index, part.choices);
    final scope = _scope(seat, part.uniform);
    return Wardrobe({
      ..._styles,
      scope: {...?_styles[scope], part.name: index},
    });
  }

  Wardrobe reset(OrcaSessionSnapshot seat, {required bool uniform}) =>
      Wardrobe({..._styles}..remove(_scope(seat, uniform)));
}
