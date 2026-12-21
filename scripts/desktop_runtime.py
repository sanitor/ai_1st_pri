"""Shared files for the desktop release templates."""
from pathlib import Path
import shutil

APP = Path(__file__).resolve().parents[1] / "apps/desktop"


def copy_runtime(runtime):
    runtime.mkdir(parents=True)
    for pattern in ("*.gd", "*.gdshader", "*.gdshaderinc"):
        for src in APP.glob(pattern):
            shutil.copy2(src, runtime)
    for name in ("project.godot", "classroom.svg", "lod5000.bin", "lod15000.bin",
                 "seat_summary.cjs"):
        shutil.copy2(APP / name, runtime)
    shutil.copytree(APP / "sources", runtime / "sources", ignore=shutil.ignore_patterns("*.cs"))
    # No global class_name scripts. The release template expects this cache.
    (runtime / ".godot").mkdir()
    (runtime / ".godot/global_script_class_cache.cfg").write_text("list=[]\n", encoding="utf8")


def notices_for(runtime, engine, run):
    notices = runtime / "notices.gd"
    notices.write_text("""extends SceneTree
func _initialize():
    var out := FileAccess.open("res://../LICENSE-Godot.txt", FileAccess.WRITE)
    out.store_line(Engine.get_license_text())
    for item in Engine.get_copyright_info():
        out.store_line(item.name)
        for part in item.parts:
            out.store_line(str(part.copyright)+" "+str(part.license))
    var licenses := Engine.get_license_info()
    for key in licenses:
        out.store_line(key+"\\n"+licenses[key])
    out.close()
    quit()
""", encoding="utf8")
    run([engine, "--headless", "-s", notices.name], runtime)
    notices.unlink()
    if not (runtime.parent / "LICENSE-Godot.txt").is_file():
        sys.exit("Missing Godot license information")
