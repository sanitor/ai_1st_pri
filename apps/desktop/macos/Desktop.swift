import Cocoa

// Never prompt for Accessibility permission during a poll or a click.
func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    AXUIElementCopyAttributeValue(element, key as CFString, &result)
    return result
}

func visible(_ pid: pid_t) -> Bool {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                              kCGNullWindowID) as? [[String: Any]]
    return windows?.contains {
        $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
    } == true
}

func show(_ app: NSRunningApplication) -> Never {
    guard let url = app.bundleURL else { exit(1) }
    let pid = app.processIdentifier
    let config = NSWorkspace.OpenConfiguration()
    config.activates = true
    config.createsNewApplicationInstance = false
    NSWorkspace.shared.openApplication(at: url, configuration: config) { reopened, _ in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            guard reopened?.processIdentifier == pid else { exit(2) }
            app.unhide()
            app.activate(options: [.activateAllWindows])
            if !visible(pid), AXIsProcessTrusted() {
                let root = AXUIElementCreateApplication(pid)
                let windows = attribute(root, kAXWindowsAttribute) as? [AXUIElement] ?? []
                if let window = windows.first(where: { attribute($0, kAXMinimizedAttribute) as? Bool == true }) {
                    AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                    AXUIElementPerformAction(window, kAXRaiseAction as CFString)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                exit(visible(pid) && app.isActive ? 0 : 2)
            }
        }
    }
    dispatchMain()
}

struct Item {
    let element: AXUIElement
    let role: String
    let label: String
    func press() { AXUIElementPerformAction(element, kAXPressAction as CFString) }
}

func items(_ root: AXUIElement) -> [Item] {
    var result: [Item] = []
    var stack = [root]
    var remaining = 3000
    while let element = stack.popLast() {
        remaining -= 1
        if remaining < 0 { return [] }
        let role = attribute(element, kAXRoleAttribute) as? String ?? ""
        if ["AXRow","AXRadioButton","AXButton","AXTab","AXGroup"].contains(role) {
            let label = [kAXTitleAttribute,kAXDescriptionAttribute,kAXLabelValueAttribute]
                .compactMap { attribute(element, $0) as? String }.first { !$0.isEmpty } ?? ""
            if !label.isEmpty { result.append(Item(element: element, role: role, label: label)) }
        }
        let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
        stack.append(contentsOf: children.reversed())
    }
    return result
}

// Closed chats appear as a timestamped row immediately before the rename
// control. Require both labels to agree and never invoke a rename action.
func reopen(_ window: AXUIElement, _ nodes: [Item], _ title: String) {
    let menus = nodes.filter {
        $0.role == "AXButton" && ["重新打开已关闭的会话","Reopen a closed chat"].contains($0.label)
    }
    guard menus.count == 1 else { return }
    let wasOpen = attribute(menus[0].element, kAXExpandedAttribute) as? Bool == true
    if !wasOpen {
        menus[0].press()
        Thread.sleep(forTimeInterval: 0.3)
    }
    let current = items(window)
    let markers = current.indices.filter {
        current[$0].role == "AXButton" && ["重命名 "+title, "Rename "+title].contains(current[$0].label)
    }
    if markers.count == 1, let index = markers.first, index > 0 {
        let candidate = current[index-1]
        if candidate.role == "AXButton", candidate.label.hasPrefix(title+" ") {
            candidate.press()
            return
        }
    }
    if !wasOpen, attribute(menus[0].element, kAXExpandedAttribute) as? Bool == true { menus[0].press() }
}

func navigate(_ action: String, _ app: NSRunningApplication) {
    guard AXIsProcessTrusted(), app.isActive, let line = readLine(),
          let data = Data(base64Encoded: line), let input = String(data: data, encoding: .utf8) else { return }
    let fields = input.components(separatedBy: "\0")
    let root = AXUIElementCreateApplication(app.processIdentifier)
    guard let window = (attribute(root, kAXWindowsAttribute) as? [AXUIElement])?.first else { return }
    var nodes = items(window)
    if action == "tab", fields.count == 1, !input.isEmpty {
        let matches = nodes.filter { ["AXRadioButton","AXTab"].contains($0.role) && $0.label == input }
        if matches.count == 1 { matches[0].press() }
        if matches.isEmpty { reopen(window, nodes, input) }
    } else if action == "workspace", fields.count == 4 {
        let projects = fields[3].components(separatedBy: "\n")
        let labels = fields[1] == "Default" ? ["Default","默认"] : [fields[1]]
        func project(_ item: Item) -> Bool { ["AXRow","AXGroup"].contains(item.role) && item.label == fields[0] }
        let parents = nodes.filter(project)
        guard parents.count == 1 else { return }
        if attribute(parents[0].element, kAXExpandedAttribute) as? Bool == false {
            AXUIElementSetAttributeValue(parents[0].element, kAXExpandedAttribute as CFString, kCFBooleanTrue)
            Thread.sleep(forTimeInterval: 0.35)
            nodes = items(window)
        }
        guard let index = nodes.firstIndex(where: project) else { return }
        let matches = nodes.dropFirst(index+1).prefix { !projects.contains($0.label) }.filter { node in
            ["AXRow","AXGroup"].contains(node.role) && labels.contains { node.label == $0 || node.label == $0+" "+fields[2] }
        }
        if matches.count == 1 { matches.first?.press() }
    }
}

let args = CommandLine.arguments
guard args.count > 1 else { exit(1) }
switch args[1] {
case "locate":
    let identifiers = ["orca": "com.stablyai.orca", "thinkrail": "ai.thinkrail.app",
                       "t3code": "com.t3tools.t3code", "codex": "com.openai.codex"]
    guard args.count == 3, let id = identifiers[args[2]] else { exit(1) }
    let apps = NSRunningApplication.runningApplications(withBundleIdentifier: id).compactMap { $0.bundleURL }
        + NSWorkspace.shared.urlsForApplications(withBundleIdentifier: id)
    for url in apps where url.isFileURL {
        if url.path.hasPrefix("/Volumes/"),
           (try? url.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true { continue }
        print(url.path)
    }
case "codex":
    let url = URL(string: "codex://threads/")!
    exit(NSWorkspace.shared.urlForApplication(toOpen: url) == nil ? 1 : 0)
case "orca":
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.stablyai.orca").first else { exit(1) }
    show(app)
default:
    guard args.count == 4, let pid = pid_t(args[2]), pid > 0,
          let app = NSRunningApplication(processIdentifier: pid), app.bundleIdentifier == "ai.thinkrail.app",
          let bundle = app.bundleURL, app.executableURL == bundle.appendingPathComponent("Contents/MacOS/bun")
    else { exit(1) }
    switch args[1] {
    case "verify": exit(0)
    case "show": show(app)
    case "workspace", "tab": navigate(args[1], app)
    default: exit(1)
    }
}
