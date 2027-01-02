"""Shared files for the desktop release templates."""
from pathlib import Path
import shutil
import sys
import zlib

APP = Path(__file__).resolve().parents[1] / "apps/desktop"


def pack_models(source, target):
    """Keep editable CLAY assets standalone. Each packaged LOD uses one shared RGBA atlas."""
    atlas_size = 1024 * 1024 * 4
    atlas = None
    for name in ("lod5000.bin", "lod15000.bin"):
        data = (source / name).read_bytes()
        if data[:4] != b"CLAY" or len(data) <= 8 + atlas_size:
            raise ValueError(f"Invalid desktop model: {name}")
        texture = data[8:8 + atlas_size]
        if atlas is not None and texture != atlas:
            raise ValueError("Desktop LOD atlases differ. Rebuild both before packaging.")
        atlas = texture
        (target / name).write_bytes(b"CLY2" + data[4:8] + data[8 + atlas_size:])
    (target / "surface.rgba.zlib").write_bytes(zlib.compress(atlas, 9))


def copy_runtime(runtime):
    runtime.mkdir(parents=True)
    shutil.copy2(APP.parents[1] / "VERSION", runtime)
    (runtime / "updates").mkdir()
    for name in ("client.cjs", "public.pem", "LICENSE-Velopack.txt"):
        if (APP / "updates" / name).exists():
            shutil.copy2(APP / "updates" / name, runtime / "updates")
    for folder in ("classroom", "overlay", "render"):
        (runtime / folder).mkdir()
        for src in (APP / folder).iterdir():
            if src.suffix in (".gd", ".gdshader", ".gdshaderinc") or src.name == "class_sign.png":
                shutil.copy2(src, runtime / folder)
    models = Path("generated/models")
    (runtime / models).mkdir(parents=True)
    pack_models(APP / models, runtime / models)
    for name in ("project.godot", "classroom.svg", "study.gd"):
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
