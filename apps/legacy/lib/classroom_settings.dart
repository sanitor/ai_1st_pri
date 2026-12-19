import 'session.dart';
import 'wardrobe.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage { system, zh, en }

class ClassroomSettings {
  const ClassroomSettings({
    this.source = SessionSource.orca,
    this.language = AppLanguage.system,
    this.folders = const [],
    this.zoom = 1,
    this.compact = false,
    this.showSummary = true,
    this.wardrobe = const Wardrobe(),
  });
  final SessionSource source;
  final AppLanguage language;
  final List<String> folders;
  final double zoom;
  final bool compact, showSummary;
  final Wardrobe wardrobe;

  // Keep the existing macOS key so upgrades retain the user's zoom.
  static const sourceKey = 'classroomSource';
  static const languageKey = 'classroomLanguage';
  static const foldersKey = 'classroomT3Folders';
  static const zoomKey = 'classroomZoom';
  static const summaryKey = 'classroomShowSummary';
  static const compactKey = 'classroomAttentionOnly';

  static Future<ClassroomSettings> load(SharedPreferencesAsync prefs) async {
    final values = await prefs.getAll(
      allowList: {
        sourceKey,
        languageKey,
        foldersKey,
        zoomKey,
        compactKey,
        summaryKey,
        Wardrobe.key,
      },
    );
    final scale = values[zoomKey];
    return ClassroomSettings(
      source:
          SessionSource.values.asNameMap()[values[sourceKey]] ??
          SessionSource.orca,
      language:
          AppLanguage.values.asNameMap()[values[languageKey]] ??
          AppLanguage.system,
      folders: values[foldersKey] is List
          ? (values[foldersKey] as List)
                .whereType<String>()
                .where(
                  (s) =>
                      s.startsWith('/') ||
                      RegExp(
                        r'^(?:[A-Za-z]:[\\/]|\\\\[^\\]+\\[^\\]+)',
                      ).hasMatch(s),
                )
                .toSet()
                .toList()
          : const [],
      zoom: scale is num && scale.isFinite ? scale.toDouble() : 1,
      wardrobe: Wardrobe.decode(values[Wardrobe.key]),
      showSummary: values[summaryKey] != false,
      compact: values[compactKey] == true,
    );
  }
}
