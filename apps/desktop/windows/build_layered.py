"""Build only the optional Windows 4.5.1 probe. All outputs stay in .godot."""
import os
from pathlib import Path
import subprocess
from run import HERE, engine_path

out = HERE / ".godot/native"
out.mkdir(parents=True, exist_ok=True)
vswhere = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft Visual Studio/Installer/vswhere.exe"
vs = subprocess.check_output([vswhere, "-latest", "-products", "*", "-requires",
    "Microsoft.VisualStudio.Component.VC.Tools.x86.x64", "-property", "installationPath"],
    text=True).strip()
if not vs:
    raise SystemExit("Install Visual Studio C++ x64 tools with the Windows SDK")
env = Path(vs) / "VC/Auxiliary/Build/vcvars64.bat"
subprocess.run([engine_path(), "--headless", "--dump-gdextension-interface"], cwd=out, check=True)
(out / "compile.cmd").write_text(f'@call "{env}" && cl /nologo /O2 /std:c++17 /EHsc /LD /I. '
    r'..\..\windows\layered.cpp /link /out:layered.dll user32.lib gdi32.lib' + "\n", encoding="mbcs")
subprocess.run(["cmd.exe", "/d", "/c", "compile.cmd"], cwd=out, check=True)
(out / "layered.gdextension").write_text("""[configuration]
entry_symbol = "layered_init"
compatibility_minimum = "4.5"
[libraries]
windows.x86_64 = "res://.godot/native/layered.dll"
""", encoding="utf8")
