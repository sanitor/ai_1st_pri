import 'package:flutter/material.dart';

class ZoomPanel extends StatelessWidget {
  const ZoomPanel({
    super.key,
    required this.zoom,
    required this.onAppearance,
    required this.compact,
    required this.showSummary,
    required this.onSummaryChanged,
    required this.onCompactChanged,
    required this.onChanged,
    required this.onClose,
  });
  final VoidCallback? onAppearance;
  final bool compact, showSummary;
  final ValueChanged<bool> onCompactChanged, onSummaryChanged;
  final double zoom;
  final ValueChanged<double> onChanged;
  final VoidCallback onClose;
  static const minimum = .6, maximum = 1.6;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfffff5dc),
    elevation: 4,
    shadowColor: const Color(0x88462817),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xff754f34), width: 1.6),
    ),
    textStyle: const TextStyle(
      color: Color(0xff523622),
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 6, 0),
          child: Row(
            children: [
              const Text('Zoom'),
              const Spacer(),
              Text('${zoom.toStringAsFixed(1)}×'),
              IconButton(
                tooltip: '关闭设置',
                icon: const Icon(Icons.close, size: 16),
                onPressed: onClose,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
          ),
          child: Slider(
            value: zoom,
            min: minimum,
            max: maximum,
            divisions: 10,
            activeColor: const Color(0xff83542b),
            inactiveColor: const Color(0xffddc69e),
            semanticFormatterCallback: (v) => '${v.toStringAsFixed(1)}×',
            onChanged: (v) => onChanged((v * 10).round() / 10),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('0.6×', style: TextStyle(fontSize: 11)),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(1),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4, horizontal: 10),
                  child: Text('重置', style: TextStyle(fontSize: 12)),
                ),
              ),
              const Text('1.6×', style: TextStyle(fontSize: 11)),
            ],
          ),
        ),
        for (final (key, label, enabled, change) in [
          ('compact', '仅显示需关注', compact, onCompactChanged),
          ('summary', '悬停显示任务摘要', showSummary, onSummaryChanged),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(child: Text(label)),
                Switch(
                  key: ValueKey(key),
                  value: enabled,
                  onChanged: change,
                  activeTrackColor: const Color(0xff83542b),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
          ),
        const Divider(height: 2, color: Color(0x44754f34)),
        InkWell(
          onTap: onAppearance,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: Row(
              children: [
                const Icon(Icons.checkroom, size: 19, color: Color(0xff754f34)),
                const SizedBox(width: 8),
                const Expanded(child: Text('学生外观')),
                if (onAppearance == null)
                  const Text('暂无学生', style: TextStyle(fontSize: 11))
                else
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Color(0xff754f34),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
