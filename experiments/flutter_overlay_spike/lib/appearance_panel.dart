import 'package:flutter/material.dart';
import 'doll.dart';
import 'orca_adapter.dart';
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
  final List<List<OrcaSessionSnapshot>> groups;
  final OrcaSessionSnapshot seat;
  final Wardrobe wardrobe;
  final ValueChanged<OrcaSessionSnapshot> onSeat;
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
    String title,
    String label,
    int index,
    int length,
    ValueChanged<int> select,
  ) => Row(
    children: [
      if (title != '动作') ...[Text(title), const SizedBox(width: 6)],
      button(
        Icons.chevron_left,
        '上一个$title',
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
        '下一个$title',
        length < 2 ? null : () => select((index + 1) % length),
      ),
    ],
  );

  Widget section(bool uniform) => SizedBox(
    height: 32,
    child: Row(
      children: [
        Text(
          uniform ? '项目统一服装' : '个人外观',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const Spacer(),
        button(
          Icons.restart_alt,
          uniform ? '重置服装' : '重置个人外观',
          () => onChange(wardrobe.reset(seat, uniform: uniform)),
        ),
      ],
    ),
  );

  Widget choices(StylePart part) {
    final selected = wardrobe.choice(seat, part);
    final columns = part.choices.length > 5 ? 3 : part.choices.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              part.title,
              style: const TextStyle(color: Color(0xff82684f)),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Wrap(
                runSpacing: 4,
                children: [
                  for (final (i, label) in part.choices.indexed)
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
    final project = groups.indexWhere(
      (g) => g.first.worktree.projectId == seat.worktree.projectId,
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
                button(Icons.arrow_back, '返回设置', onBack),
                const Text('学生外观'),
                const Spacer(),
                button(Icons.close, '关闭外观设置', onClose),
              ],
            ),
            picker(
              '项目',
              seat.worktree.projectName,
              project,
              groups.length,
              (i) => onSeat(groups[i].first),
            ),
            picker(
              '成员',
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
  static const groups = {
    '造型': [StylePart.hair, StylePart.tint, StylePart.face],
    '眉眼': [StylePart.eyes, StylePart.size, StylePart.gap, StylePart.brow],
    '面容': [StylePart.mouth, StylePart.cheeks, StylePart.glasses],
    '服装': [StylePart.shirt, StylePart.pants, StylePart.shoes],
  };
  static const poses = {
    '正面': 'portrait',
    '举手': 'waiting_user',
    '低头': 'working',
    '托腮': 'idle',
    '领奖': 'completed',
    '趴桌': 'failed',
  };
  @override
  Widget build(BuildContext context) {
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
                    '动作',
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
                  panel.section(parts.first.uniform),
                  for (final part in parts) panel.choices(part),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
