import 'l10n/strings.dart';
import 'package:flutter/material.dart';
import 'doll.dart';
import 'session.dart';
import 'wardrobe.dart';

class AppearancePanel extends StatelessWidget {
  const AppearancePanel({
    super.key,
    required this.rig,
    required this.groups,
    required this.seat,
    required this.wardrobe,
    required this.onSeat,
    required this.onChange,
    required this.onBack,
    required this.onClose,
  });
  final DollRig rig;
  final List<List<SessionSnapshot>> groups;
  final SessionSnapshot seat;
  final Wardrobe wardrobe;
  final ValueChanged<SessionSnapshot> onSeat;
  final ValueChanged<Wardrobe> onChange;
  final VoidCallback onBack, onClose;

  static const ink = Color(0xff523622);
  Widget button(IconData icon, String title, VoidCallback? action) =>
      IconButton(
        icon: Icon(icon, size: 18),
        tooltip: title,
        color: ink,
        onPressed: action,
        constraints: const BoxConstraints.tightFor(width: 30, height: 30),
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );

  Widget picker(
    Strings l,
    String title,
    String label,
    int index,
    int length,
    ValueChanged<int> select,
  ) => Row(
    children: [
      if (title != l.action) ...[Text(title), const SizedBox(width: 6)],
      button(
        Icons.chevron_left,
        l.previous(title),
        length < 2 ? null : () => select((index - 1) % length),
      ),
      Expanded(
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      Text(
        '${index + 1}/$length',
        style: const TextStyle(fontSize: 10, color: Color(0xff816849)),
      ),
      button(
        Icons.chevron_right,
        l.next(title),
        length < 2 ? null : () => select((index + 1) % length),
      ),
    ],
  );

  Widget section(Strings l, bool uniform) => SizedBox(
    height: 32,
    child: Row(
      children: [
        Text(
          uniform ? l.uniform : l.personal,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const Spacer(),
        button(
          Icons.restart_alt,
          uniform ? l.resetUniform : l.resetPersonal,
          () => onChange(wardrobe.reset(seat, uniform: uniform)),
        ),
      ],
    ),
  );

  Widget choices(Strings l, StylePart part) {
    final labels = part.choices(l);
    final selected = wardrobe.choice(seat, part);
    final columns = labels.length > 5 ? 3 : labels.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              part.title(l),
              style: const TextStyle(color: Color(0xff82684f)),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Wrap(
                runSpacing: 4,
                children: [
                  for (final (i, label) in labels.indexed)
                    SizedBox(
                      width: box.maxWidth / columns,
                      height: 31,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Material(
                          color: i == selected
                              ? const Color(0xff744b2d)
                              : const Color(0xfffffdf6),
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () =>
                                onChange(wardrobe.select(seat, part, i)),
                            child: Center(
                              child: Semantics(
                                selected: i == selected,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: i == selected ? Colors.white : ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context);
    final project = groups.indexWhere(
      (g) => g.first.projectId == seat.projectId,
    );
    final members = groups[project];
    final index = members.indexOf(seat);
    return Material(
      color: const Color(0xfffff5dc),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xff754f34), width: 1.6),
      ),
      textStyle: const TextStyle(
        color: ink,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                button(Icons.arrow_back, l.back, onBack),
                Text(l.students),
                const Spacer(),
                button(Icons.close, l.closeAppearance, onClose),
              ],
            ),
            picker(
              l,
              l.project,
              seat.worktree.projectName ?? l.unnamed,
              project,
              groups.length,
              (i) => onSeat(groups[i].first),
            ),
            picker(
              l,
              l.member,
              '${seat.worktree.displayName} · ${seat.agent.agentType ?? "Agent"}',
              index,
              members.length,
              (i) => onSeat(members[i]),
            ),
            const Divider(height: 14, color: Color(0x44754f34)),
            _Editor(panel: this),
          ],
        ),
      ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor({required this.panel});
  final AppearancePanel panel;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  int page = 0, pose = 0;
  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context);
    final groups = {
      l.tabLook: [StylePart.hair, StylePart.tint, StylePart.face],
      l.tabEyes: [
        StylePart.eyes,
        StylePart.size,
        StylePart.gap,
        StylePart.brow,
      ],
      l.tabFace: [StylePart.mouth, StylePart.cheeks, StylePart.glasses],
      l.tabClothes: [StylePart.shirt, StylePart.pants, StylePart.shoes],
    };
    final poses = {
      l.front: 'portrait',
      l.raised: 'waiting_user',
      l.writing: 'working',
      l.resting: 'idle',
      l.prize: 'completed',
      l.tired: 'failed',
    };
    final panel = widget.panel;
    final parts = groups.values.elementAt(page);
    return Column(
      children: [
        Row(
          children: [
            for (final (i, title) in groups.keys.indexed)
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: page == i
                        ? Colors.white
                        : AppearancePanel.ink,
                    backgroundColor: page == i ? const Color(0xff744b2d) : null,
                    minimumSize: const Size(0, 33),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => setState(() => page = i),
                  child: Text(title),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            SizedBox(
              width: 128,
              child: Column(
                children: [
                  SizedBox(
                    width: 128,
                    height: 192,
                    child: Doll(
                      rig: panel.rig,
                      action: poses.values.elementAt(pose),
                      outfit: panel.wardrobe.outfit(panel.seat),
                    ),
                  ),
                  panel.picker(
                    l,
                    l.action,
                    poses.keys.elementAt(pose),
                    pose,
                    poses.length,
                    (i) => setState(() => pose = i),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                children: [
                  panel.section(l, parts.first.uniform),
                  for (final part in parts) panel.choices(l, part),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

extension StyleLabels on StylePart {
  String title(Strings l) => switch (this) {
    StylePart.shirt => l.partShirt,
    StylePart.pants => l.partPants,
    StylePart.shoes => l.partShoes,
    StylePart.hair => l.partHair,
    StylePart.face => l.partFace,
    StylePart.tint => l.partTint,
    StylePart.eyes => l.partEyes,
    StylePart.size => l.partSize,
    StylePart.gap => l.partGap,
    StylePart.brow => l.partBrow,
    StylePart.mouth => l.partMouth,
    StylePart.cheeks => l.partCheeks,
    StylePart.glasses => l.partGlasses,
  };
  List<String> choices(Strings l) => switch (this) {
    StylePart.shirt => [
      l.shirt0,
      l.shirt1,
      l.shirt2,
      l.shirt3,
      l.shirt4,
      l.shirt5,
      l.shirt6,
    ],
    StylePart.pants => [l.pants0, l.pants1, l.pants2, l.pants3],
    StylePart.shoes => [l.shoes0, l.shoes1],
    StylePart.hair => [l.hair0, l.hair1, l.hair2, l.hair3],
    StylePart.face => [l.face0, l.face1, l.face2],
    StylePart.tint => [l.tint0, l.tint1, l.tint2, l.tint3, l.tint4, l.tint5],
    StylePart.eyes => [l.eyes0, l.eyes1, l.eyes2, l.eyes3, l.eyes4, l.eyes5],
    StylePart.size => [l.size0, l.size1, l.size2],
    StylePart.gap => [l.gap0, l.gap1, l.gap2],
    StylePart.brow => [l.brow0, l.brow1, l.brow2, l.brow3],
    StylePart.mouth => [l.mouth0, l.mouth1, l.mouth2, l.mouth3],
    StylePart.cheeks => [l.cheeks0, l.cheeks1, l.cheeks2, l.cheeks3],
    StylePart.glasses => [
      l.glasses0,
      l.glasses1,
      l.glasses2,
      l.glasses3,
      l.glasses4,
    ],
  };
}
