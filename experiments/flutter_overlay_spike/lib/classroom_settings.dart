import 'wardrobe.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ClassroomSettings {
  const ClassroomSettings({
    this.zoom = 1,
    this.compact = false,
    this.wardrobe = const Wardrobe(),
  });
  final double zoom;
  final bool compact;
  final Wardrobe wardrobe;

  // Keep the existing macOS key so upgrades retain the user's zoom.
  static const zoomKey = 'classroomZoom';
  static const compactKey = 'classroomAttentionOnly';

  static Future<ClassroomSettings> load(SharedPreferencesAsync prefs) async {
    final values = await prefs.getAll(
      allowList: {zoomKey, compactKey, Wardrobe.key},
    );
    final scale = values[zoomKey];
    return ClassroomSettings(
      zoom: scale is num && scale.isFinite ? scale.toDouble() : 1,
      wardrobe: Wardrobe.decode(values[Wardrobe.key]),
      compact: values[compactKey] == true,
    );
  }
}
