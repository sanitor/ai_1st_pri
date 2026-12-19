import 'classroom_settings.dart';
import 'session.dart';
import 'l10n/strings.dart';
import 'package:flutter/material.dart';

class ZoomPanel extends StatelessWidget {
  const ZoomPanel({
    super.key,
    required this.zoom,
    required this.source,
    required this.language,
    required this.folderCount,
    this.connectionError,
    required this.onSource,
    required this.onLanguage,
    required this.onFolders,
    required this.onAppearance,
    required this.compact,
    required this.showSummary,
    required this.onSummaryChanged,
    required this.onCompactChanged,
    required this.onChanged,
    required this.onClose,
  });
  final SessionSource source;
  final AppLanguage language;
  final int folderCount;
  final String? connectionError;
  final ValueChanged<SessionSource> onSource;
  final ValueChanged<AppLanguage> onLanguage;
  final VoidCallback onFolders;
  final VoidCallback? onAppearance;

  Widget selector<T extends Enum>(
    String title,
    T current,
    List<T> values,
    String Function(T) label,
    ValueChanged<T> select,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 11, color: Color(0xff82684f)),
        ),
        Row(
          children: [
            for (final value in values)
              Expanded(
                child: Semantics(
                  selected: current == value,
                  button: true,
                  child: Material(
                    color: current == value
                        ? const Color(0xff83542b)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () => select(value),
                      child: SizedBox(
                        height: 32,
                        child: Center(
                          child: Text(
                            label(value),
                            style: TextStyle(
                              fontSize: 12,
                              color: current == value
                                  ? Colors.white
                                  : const Color(0xff523622),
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
      ],
    ),
  );

  final bool compact, showSummary;
  final ValueChanged<bool> onCompactChanged, onSummaryChanged;
  final double zoom;
  final ValueChanged<double> onChanged;
  final VoidCallback onClose;
  static const minimum = .6, maximum = 1.6;

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context);
    return Material(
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
      child: SingleChildScrollView(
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
                    tooltip: l.closeSettings,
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
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 10,
                      ),
                      child: Text(l.reset, style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const Text('1.6×', style: TextStyle(fontSize: 11)),
                ],
              ),
            ),
            for (final (key, label, enabled, change) in [
              ('compact', l.attentionOnly, compact, onCompactChanged),
              ('summary', l.summaries, showSummary, onSummaryChanged),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.checkroom,
                      size: 19,
                      color: Color(0xff754f34),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(l.students)),
                    if (onAppearance == null)
                      Text(l.empty, style: TextStyle(fontSize: 11))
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
            selector(
              connectionError ?? l.source,
              source,
              SessionSource.values,
              (e) => e.label,
              onSource,
            ),
            if (source == SessionSource.t3code)
              TextButton(
                onPressed: onFolders,
                child: Text(
                  folderCount == 0
                      ? l.chooseFolders
                      : l.folderCount(folderCount),
                ),
              ),
            if (source == SessionSource.thinkRail)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(l.thinkHint),
              ),
            selector(
              l.language,
              language,
              AppLanguage.values,
              (e) => switch (e) {
                AppLanguage.system => l.system,
                AppLanguage.en => 'English',
                AppLanguage.zh => '简体中文',
              },
              onLanguage,
            ),
          ],
        ),
      ),
    );
  }
}
