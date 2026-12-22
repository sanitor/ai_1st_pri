using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Windows.Automation;
using System.Threading;
using System.Runtime.InteropServices;

// Confirm that the endpoint from ThinkRail's log belongs to its desktop
// window, not a standalone CLI, an unrelated Bun process or a reused port.
static class Desktop {
    [DllImport("iphlpapi.dll")]
    static extern uint GetExtendedTcpTable(IntPtr table, ref int size, bool sort,
        int family, int kind, uint reserved);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr window, int command);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();

    static bool OwnsListener(int pid, int port) {
        int size = 0;
        const int IPv4 = 2, OwnerPidListener = 3;
        GetExtendedTcpTable(IntPtr.Zero, ref size, false, IPv4, OwnerPidListener, 0);
        if (size < 4) return false;
        IntPtr table = Marshal.AllocHGlobal(size);
        try {
            if (GetExtendedTcpTable(table, ref size, false, IPv4, OwnerPidListener, 0) != 0) return false;
            int count = Marshal.ReadInt32(table);
            // MIB_TCPROW_OWNER_PID has six DWORDs. Ports use network byte order.
            for (int i=0, p=4; i<count && p+24<=size; i++,p+=24) {
                if (Marshal.ReadInt32(table,p+20) == pid &&
                    Marshal.ReadInt32(table,p+4) == 0x0100007f &&
                    256*Marshal.ReadByte(table,p+8)+Marshal.ReadByte(table,p+9) == port) return true;
            }
            return false;
        } finally { Marshal.FreeHGlobal(table); }
    }

    static AutomationElement Unique(AutomationElement root, ControlType kind, string name) {
        if (String.IsNullOrWhiteSpace(name)) return null;
        var nodes = root.FindAll(TreeScope.Descendants,
            new AndCondition(new PropertyCondition(AutomationElement.ControlTypeProperty,kind),
                new PropertyCondition(AutomationElement.NameProperty,name)));
        return nodes.Count==1 ? nodes[0] : null;
    }

    // The app exposes projects and workspaces as ordered sibling tree items.
    // Search only within this project's subtree and refuse ambiguous matches.
    static void SelectWorkspace(AutomationElement root, string project, string workspace, string branch, string[] projects) {
        var parent = Unique(root,ControlType.TreeItem,project);
        if (parent==null) return;
        object pattern;
        if (parent.TryGetCurrentPattern(ExpandCollapsePattern.Pattern,out pattern)) {
            var group = (ExpandCollapsePattern)pattern;
            if (group.Current.ExpandCollapseState==ExpandCollapseState.Collapsed) {
                group.Expand();
                Thread.Sleep(400);
            }
        }
        var walker = TreeWalker.ControlViewWalker;
        AutomationElement target = null;
        for (var node=walker.GetNextSibling(parent);node!=null;node=walker.GetNextSibling(node)) {
            string name = node.Current.Name;
            if (Array.IndexOf(projects,name)>=0) break;
            if (node.Current.ControlType!=ControlType.TreeItem) continue;
            if (name!=workspace && name!=workspace+" "+branch &&
                !(workspace=="Default" && (name=="默认" || name=="默认 "+branch))) continue;
            if (target!=null) return;
            target=node;
        }
        if (target!=null && target.TryGetCurrentPattern(SelectionItemPattern.Pattern,out pattern))
            ((SelectionItemPattern)pattern).Select();
    }

    static void Reopen(AutomationElement root, string title) {
        object pattern;
        var menu = Unique(root,ControlType.Button,"重新打开已关闭的会话")
                ?? Unique(root,ControlType.Button,"Reopen a closed chat");
        if (menu==null || !menu.TryGetCurrentPattern(ExpandCollapsePattern.Pattern,out pattern)) return;
        var popup = (ExpandCollapsePattern)pattern;
        bool opened = popup.Current.ExpandCollapseState==ExpandCollapseState.Collapsed;
        if (opened) { popup.Expand(); Thread.Sleep(300); }
        var dialog = Unique(root,ControlType.Window,"最近关闭") ?? Unique(root,ControlType.Window,"Recently closed");
        if (dialog!=null) {
            var rename = Unique(dialog,ControlType.Button,"重命名 "+title) ?? Unique(dialog,ControlType.Button,"Rename "+title);
            // The reopen button includes a relative timestamp. Match its exact
            // sibling label too. Never invoke the rename or delete controls.
            var row = rename==null ? null : TreeWalker.ControlViewWalker.GetPreviousSibling(rename);
            if (row!=null && row.Current.ControlType==ControlType.Button &&
                row.Current.Name.StartsWith(title+" ",StringComparison.Ordinal) &&
                row.TryGetCurrentPattern(InvokePattern.Pattern,out pattern)) {
                ((InvokePattern)pattern).Invoke();
                return;
            }
        }
        if (opened) popup.Collapse();
    }

    static void Navigate(IntPtr window, string action) {
        // No user data on the command line. No injected keys or mouse events.
        var root = AutomationElement.FromHandle(window);
        var parts = Encoding.UTF8.GetString(Convert.FromBase64String(Console.ReadLine())).Split('\0');
        if (action=="workspace" && parts.Length>=4)
            SelectWorkspace(root,parts[0],parts[1],parts[2],parts[3].Split('\n'));
        if (action=="tab" && parts.Length==1) {
            var tab = Unique(root,ControlType.TabItem,parts[0]);
            object pattern;
            if (tab!=null && tab.TryGetCurrentPattern(SelectionItemPattern.Pattern,out pattern))
                ((SelectionItemPattern)pattern).Select();
            else if (tab==null) Reopen(root,parts[0]);
        }
    }

    [MTAThread]
    static int Main(string[] args) {
        if (args.Length == 2 && args[0] == "locate") return AppLocator.Print(args[1]);
        int pid, port;
        if (args.Length != 3 || !int.TryParse(args[1],out pid) || !int.TryParse(args[2],out port)) return 1;
        string expected = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            @"ai.thinkrail.app\stable\app\bin\bun.exe");
        try {
            using (var app = Process.GetProcessById(pid)) {
                string actual = app.MainModule.FileName;
                if (!String.Equals(expected,actual,StringComparison.OrdinalIgnoreCase)) {
                    if (!actual.EndsWith(@"\app\bin\bun.exe",StringComparison.OrdinalIgnoreCase)) return 1;
                    bool registered = false;
                    foreach (string file in AppLocator.Find("thinkrail"))
                        if (String.Equals(file,actual,StringComparison.OrdinalIgnoreCase)) registered = true;
                    if (!registered) return 1;
                }
                IntPtr window = app.MainWindowHandle;
                if (window == IntPtr.Zero || !OwnsListener(pid,port)) return 1;
                if (args[0] == "verify") return 0;
                if (args[0]=="workspace" || args[0]=="tab") {
                    Navigate(window,args[0]);
                    return 0;
                }
                if (args[0] != "show") return 1;
                if (IsIconic(window)) {
                    ShowWindowAsync(window,9);
                    for (int i=0;i<25 && IsIconic(window);i++) System.Threading.Thread.Sleep(20);
                }
                ShowWindowAsync(window,5);
                SetForegroundWindow(window);
                for (int i=0;i<10 && GetForegroundWindow()!=window;i++) Thread.Sleep(20);
                return GetForegroundWindow()==window && !IsIconic(window) ? 0 : 2;
            }
        } catch (Exception) { return 1; }
    }
}
