using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

// Run only after Orca acknowledges the exact terminal switch.
static class RevealOrca {
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr window, int command);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();

    static int Main() {
        foreach (var app in Process.GetProcessesByName("Orca")) {
            using (app) {
                IntPtr window = app.MainWindowHandle;
                if (window == IntPtr.Zero) continue;
                if (IsIconic(window)) {
                    ShowWindowAsync(window, 9); // SW_RESTORE
                    for (int i=0; i<25 && IsIconic(window); i++)
                        System.Threading.Thread.Sleep(20);
                }
                if (GetForegroundWindow() != window) SetForegroundWindow(window);
                return GetForegroundWindow() == window && !IsIconic(window) ? 0 : 1;
            }
        }
        return 1;
    }
}
