import Foundation

// Replace the launcher in place so Finder tracks the overlay's lifetime.
let bin = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS")
let runtime = Bundle.main.resourceURL!.appendingPathComponent("runtime")
let flags = CommandLine.arguments.dropFirst()
let check = flags.contains("--check")
let godot = bin.appendingPathComponent("Godot").path
var args = [godot, "--path", runtime.path]
args += check ? ["--headless", "--quit-after", "240"] :
    ["--rendering-method", "mobile", "--rendering-driver", "metal",
     "--audio-driver", "Dummy", "--resolution", "136x180"]
args += ["-s", "study.gd", "--", "--perspective", "--lod", "auto", "--blue"]
if check {
    args.append("--check")
} else {
    args += ["--ssao", "--overlay", "--async-hit", "--projects"]
    args += flags.contains("--demo") ? ["--classroom-demo"] :
        ["--orca-node", bin.appendingPathComponent("node").path]
    if flags.contains("--orca-check") { args.append("--orca-check") }
}
let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
setenv("PATH", bin.path + ":" + path + ":/opt/homebrew/bin:/usr/local/bin", 1)
let argv = args.map { strdup($0) } + [nil]
execv(godot, argv)
perror("Cannot launch Godot")
exit(1)
