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
      Text(title),
      const SizedBox(width: 6),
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

  Widget choices(StylePart part) => SizedBox(
    height: 36,
    child: Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(
            part.title,
            style: const TextStyle(color: Color(0xff82684f)),
          ),
        ),
        for (final (index, label) in part.choices.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: wardrobe.choice(seat, part) == index
                    ? const Color(0xff744b2d)
                    : const Color(0xfffffdf6),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onChange(wardrobe.select(seat, part, index)),
                  child: SizedBox(
                    height: 29,
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          color: wardrobe.choice(seat, part) == index
                              ? Colors.white
                              : ink,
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
  );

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
            Row(
              children: [
                SizedBox(
                  width: 128,
                  height: 192,
                  child: Doll(
                    rig: rig,
                    action: 'waiting_user',
                    outfit: wardrobe.outfit(seat),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      section(true),
                      for (final part in StylePart.values.where(
                        (p) => p.uniform,
                      ))
                        choices(part),
                      const SizedBox(height: 6),
                      section(false),
                      for (final part in StylePart.values.where(
                        (p) => !p.uniform,
                      ))
                        choices(part),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
