using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using System.Collections.Generic;
using System.Linq;

// Windows GUI entry point. The child runtime resolves res:// from its own directory.
static class Launcher {
    static readonly string Home = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "runtime");
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct Display {
        public int size;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string name;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string adapter;
        public int flags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string id;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string key;
    }
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    static extern bool EnumDisplayDevices(string device, int index, ref Display info, int flags);

    static ProcessStartInfo Runtime(string args) {
        return new ProcessStartInfo(Path.Combine(Home, "godot.exe"), args) {
            UseShellExecute = false, WorkingDirectory = Home, CreateNoWindow = true
        };
    }

    // Use Godot's own adapter order, as in display_gpu.py. On ambiguous
    // multi-monitor systems leave adapter selection to the engine.
    static string Adapter(string render) {
        var active = new HashSet<string>();
        var info = new Display { size = Marshal.SizeOf(typeof(Display)) };
        for (int i=0; EnumDisplayDevices(null,i,ref info,0); i++)
            if ((info.flags & 9) == 1) active.Add(info.adapter);
        if (active.Count != 1) return "";
        var probe = Runtime(render + "--minimized --verbose -s gpu_probe.gd");
        probe.RedirectStandardOutput = true;
        var matches = new List<string>();
        using (var p = new Process { StartInfo = probe }) {
            p.OutputDataReceived += (sender,line) => {
                if (line.Data == null) return;
                var m = Regex.Match(line.Data, @"^\s*#(\d+): (.+?) - Supported,");
                if (m.Success && m.Groups[2].Value.EndsWith(active.Single(), StringComparison.Ordinal)) matches.Add(m.Groups[1].Value);
            };
            p.Start();
            p.BeginOutputReadLine();
            if (!p.WaitForExit(25000)) { p.Kill(); return ""; }
            p.WaitForExit();
            if (p.ExitCode != 0 || matches.Count != 1) return "";
        }
        return "--gpu-index " + matches[0] + " ";
    }

    [STAThread]
    static int Main(string[] args) {
        // Velopack lifecycle hooks must exit before probing the GPU or starting Godot.
        if (args.Length > 0 && args[0].StartsWith("--veloapp-", StringComparison.Ordinal)) return 0;
        bool check = args.Length == 1 && args[0] == "--check";
        try {
            string node = Path.Combine(Home,"node.exe");
            if (check && !File.Exists(node)) throw new FileNotFoundException("Extract the entire ZIP before starting AI First Pri.");
            // Vulkan may present transparent pixels as opaque black on Windows.
            string driver = "d3d12";
            bool demo = false;
            if (!check) {
                for (int i=0; i<args.Length; i++) {
                    if (args[i] == "--demo") demo = true;
                    else if (args[i] == "--driver" && i+1 < args.Length &&
                             (args[i+1] == "vulkan" || args[i+1] == "d3d12"))
                        driver = args[++i];
                    else throw new ArgumentException("Usage: AI First Pri.exe [--demo] [--driver vulkan|d3d12]");
                }
            }
            string render = "--rendering-method mobile --rendering-driver " + driver + " --audio-driver Dummy ";
            string options = check ? "--headless --quit-after 240 " : render + Adapter(render) + "--resolution 136x180 ";
            options += "-s study.gd -- --perspective --lod auto --blue ";
            if (check) options += "--check";
            else {
                // Godot 4.5.1 does not support our async readback on D3D12.
                options += "--ssao --overlay --projects ";
                options += driver == "d3d12" ? "--point-hit " : "--async-hit ";
                options += demo ? "--classroom-demo" : "--orca-node \"" + node + "\"";
            }
            var start = Runtime(options);
            if (!check) { Process.Start(start); return 0; }
            start.RedirectStandardOutput = true;
            using (var child = Process.Start(start)) {
                var log = child.StandardOutput.ReadToEnd();
                child.WaitForExit();
                return child.ExitCode == 0 && log.Contains("PASS LOD:") && log.Contains("PASS 144 poses") ? 0 : 1;
            }
        } catch (Exception ex) {
            if (!check) MessageBox.Show(ex.Message, "AI First Pri");
            return 1;
        }
    }
}
