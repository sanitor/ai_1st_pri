// Only public OS assets. Never inspect the running Dock or the user's desktop.
import AppKit
let target = URL(fileURLWithPath:"dist/film-v2",isDirectory:true)
try FileManager.default.createDirectory(at:target,withIntermediateDirectories:true)
let apps = ["Finder","Safari","Mail","Messages","Maps","Photos","FaceTime","Notes","Reminders","Music","App Store","System Settings","Terminal"]
for (i,name) in apps.enumerated(){
    let dir = i == 0 ? "/System/Library/CoreServices/" : i == 1 ? "/Applications/" : name == "Terminal" ? "/System/Applications/Utilities/" : "/System/Applications/"
    let image = NSWorkspace.shared.icon(forFile:dir+name+".app")
    image.size = NSSize(width:256,height:256)
    let data = NSBitmapImageRep(data:image.tiffRepresentation!)!.representation(using:.png,properties:[:])!
    try data.write(to:target.appendingPathComponent("dock-\(i).png"))
}
