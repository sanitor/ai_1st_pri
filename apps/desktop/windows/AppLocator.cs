using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using Microsoft.Win32;

// Registry values are hints only. Never execute command lines from the registry.
static class AppLocator {
    static string[] Names(string id) {
        switch (id) {
            case "orca": return new [] {"Orca"};
            case "t3code": return new [] {"T3 Code (Beta)", "T3 Code"};
            case "thinkrail": return new [] {"ThinkRail"};
            case "codex": return new [] {"Codex", "ChatGPT"};
            default: throw new ArgumentException();
        }
    }

    static string Read(RegistryKey key, string name) {
        return (key.GetValue(name) as string ?? "").Trim().Trim('"');
    }

    static void Add(HashSet<string> paths, string path, string[] names) {
        if (path.Length < 3 || path[1] != ':' || path[2] != '\\') return;
        if (File.Exists(path)) path = Path.GetDirectoryName(path);
        if (!Directory.Exists(path)) return;
        foreach (var name in names) {
            string exe = Path.Combine(path, name + ".exe");
            if (File.Exists(exe)) paths.Add(exe);
        }
        if (names[0] != "ThinkRail") return;
        foreach (var rel in new [] {@"app\bin\bun.exe", @"stable\app\bin\bun.exe"}) {
            var bun = Path.Combine(path,rel);
            if (File.Exists(bun)) paths.Add(bun);
        }
    }

    public static IEnumerable<string> Find(string id) {
        var names = Names(id);
        var paths = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var hive in new [] { RegistryHive.CurrentUser, RegistryHive.LocalMachine })
        foreach (var view in new [] { RegistryView.Registry64, RegistryView.Registry32 }) {
            try {
                using (var root = RegistryKey.OpenBaseKey(hive,view))
                using (var software = root.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion")) {
                    if (software == null) continue;
                    foreach (var name in names)
                        using (var app = software.OpenSubKey(@"App Paths\" + name + ".exe"))
                            if (app != null) Add(paths, Read(app, null), names);
                    using (var uninstall = software.OpenSubKey("Uninstall")) {
                        if (uninstall == null) continue;
                        foreach (var sub in uninstall.GetSubKeyNames()) {
                            try {
                                using (var app = uninstall.OpenSubKey(sub)) {
                                    if (app == null) continue;
                                    var display = Read(app,"DisplayName");
                                    if (!Array.Exists(names, n => display.Equals(n,StringComparison.OrdinalIgnoreCase)
                                        || display.StartsWith(n+" ",StringComparison.OrdinalIgnoreCase))) continue;
                                    Add(paths, Read(app,"InstallLocation"), names);
                                    var icon = Read(app,"DisplayIcon");
                                    int comma = icon.LastIndexOf(',');
                                    Add(paths,(comma < 0 ? icon : icon.Substring(0,comma)).Trim('"'),names);
                                }
                            } catch (UnauthorizedAccessException) {} catch (IOException) {} catch (ArgumentException) {}
                        }
                    }
                }
            } catch (UnauthorizedAccessException) {} catch (IOException) {}
        }
        if (id == "codex") {
            // Packaged apps may not have a classic uninstall entry.
            try {
                using (var packages = Registry.CurrentUser.OpenSubKey(
                    @"Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages")) {
                    if (packages != null) foreach (var sub in packages.GetSubKeyNames()) {
                        if (!sub.StartsWith("OpenAI.Codex_",StringComparison.OrdinalIgnoreCase)
                            && !sub.StartsWith("OpenAI.ChatGPT_",StringComparison.OrdinalIgnoreCase)) continue;
                        using (var package = packages.OpenSubKey(sub)) {
                            if (package == null) continue;
                            var root = Read(package,"PackageRootFolder");
                            Add(paths,root,names);
                            Add(paths,Path.Combine(root,"app"),names);
                        }
                    }
                }
            } catch (UnauthorizedAccessException) {} catch (IOException) {} catch (ArgumentException) {}
        }
        return paths;
    }

    public static int Print(string id) {
        using (var output = new StreamWriter(Console.OpenStandardOutput(),new UTF8Encoding(false))) {
            foreach (var path in Find(id)) output.WriteLine(path);
            if (id == "codex") {
                using (var key = Registry.ClassesRoot.OpenSubKey("codex"))
                    if (key != null && key.GetValue("URL Protocol") != null) output.WriteLine("protocol");
            }
        }
        return 0;
    }
}
