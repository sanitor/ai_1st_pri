import 'dart:convert';
import 'dart:math';
import 'doll.dart';
import 'orca_adapter.dart';

enum StylePart {
  shirt('上衣', ['橄榄绿', '浅蓝', '砖红', '海军领', '连帽衫', '工装', '针织衫']),
  pants('裤子', ['卡其', '牛仔蓝', '藏青', '苔绿']),
  shoes('鞋子', ['帆布鞋', '棕皮鞋']),
  hair('发型', ['碎发', '侧分', '短发', '双丸子']),
  face('预设', ['圆眼', '豆豆眼', '红脸颊']),
  tint('发色', ['原色', '墨黑', '赤褐', '金发', '深棕', '浅棕']),
  eyes('眼型', ['随预设', '圆眼', '豆豆眼', '杏眼', '星眸', '望天眼']),
  size('大小', ['标准', '小', '大']),
  gap('眼距', ['标准', '窄', '宽']),
  brow('眉形', ['自然', '平眉', '弯眉', '浓眉']),
  mouth('嘴型', ['自然', '浅笑', '猫嘴', '小圆嘴']),
  cheeks('脸颊', ['随预设', '素颜', '腮红', '雀斑']),
  glasses('眼镜', ['无', '圆框', '方框', '玳瑁', '金丝']);

  const StylePart(this.title, this.choices);
  final String title;
  final List<String> choices;
  bool get uniform => this == shirt || this == pants || this == shoes;

  int defaultFor(OrcaSessionSnapshot seat) {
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
  Wardrobe initialize(Iterable<OrcaSessionSnapshot> seats, Random random) {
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
                  : random.nextInt(part.choices.length),
        };
      }
    }
    return additions.isEmpty ? this : Wardrobe({..._styles, ...additions});
  }

  Wardrobe select(OrcaSessionSnapshot seat, StylePart part, int index) {
    RangeError.checkValidIndex(index, part.choices);
    final scope = _scope(seat, part.uniform);
    return Wardrobe({
      ..._styles,
      scope: {...?_styles[scope], part.name: index},
    });
  }

  Wardrobe reset(OrcaSessionSnapshot seat, {required bool uniform}) =>
      Wardrobe({
        ..._styles,
        _scope(seat, uniform): {
          for (final part in StylePart.values)
            if (part.uniform == uniform) part.name: part.defaultFor(seat),
        },
      });
}
