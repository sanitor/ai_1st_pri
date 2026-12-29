import Gio from 'gi://Gio';
import Meta from 'gi://Meta';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

const IFACE_XML = `
<node>
  <interface name="org.aifirstpri.Desktop">
    <method name="Ping">
      <arg type="s" direction="out" name="status"/>
    </method>
    <method name="GetWorkArea">
      <arg type="i" direction="in" name="monitor"/>
      <arg type="i" direction="out" name="x"/>
      <arg type="i" direction="out" name="y"/>
      <arg type="i" direction="out" name="width"/>
      <arg type="i" direction="out" name="height"/>
      <arg type="d" direction="out" name="scale"/>
    </method>
    <method name="GetPointer">
      <arg type="i" direction="out" name="x"/>
      <arg type="i" direction="out" name="y"/>
    </method>
    <method name="PlaceWindow">
      <arg type="i" direction="in" name="pid"/>
      <arg type="s" direction="in" name="title"/>
      <arg type="i" direction="in" name="x"/>
      <arg type="i" direction="in" name="y"/>
      <arg type="b" direction="in" name="above"/>
      <arg type="b" direction="in" name="sticky"/>
      <arg type="b" direction="out" name="ok"/>
    </method>
    <method name="ActivateWindow">
      <arg type="s" direction="in" name="wmClass"/>
      <arg type="i" direction="in" name="pid"/>
      <arg type="b" direction="out" name="ok"/>
    </method>
  </interface>
</node>`;

function allWindows() {
    return global.get_window_actors()
        .map(actor => actor.get_meta_window())
        .filter(win => win != null);
}

function isClassroomWindow(win, pid, title) {
    if (pid <= 0 || win.get_pid() !== pid)
        return false;
    if (title && win.get_title() !== title)
        return false;
    return true;
}

function matchesTarget(win, wmClass, pid) {
    if (win.get_window_type() !== Meta.WindowType.NORMAL)
        return false;
    if (pid > 0 && win.get_pid() === pid)
        return true;
    if (!wmClass)
        return false;
    const expected = wmClass.toLowerCase();
    const cls = (win.get_wm_class() || '').toLowerCase();
    const inst = (win.get_wm_class_instance() || '').toLowerCase();
    return cls === expected || inst === expected;
}

export default class AiFirstPriBridgeExtension extends Extension {
    enable() {
        this._dbus = Gio.DBusExportedObject.wrapJSObject(IFACE_XML, this);
        this._dbus.export(Gio.DBus.session, '/org/aifirstpri/Desktop');
        this._nameId = Gio.bus_own_name(
            Gio.BusType.SESSION,
            'org.aifirstpri.Desktop',
            Gio.BusNameOwnerFlags.REPLACE,
            null,
            null,
            null,
        );
    }

    disable() {
        if (this._nameId) {
            Gio.bus_unown_name(this._nameId);
            this._nameId = 0;
        }
        if (this._dbus) {
            this._dbus.unexport();
            this._dbus = null;
        }
    }

    Ping() {
        return 'ok';
    }

    GetWorkArea(monitor) {
        const count = Main.layoutManager.monitors.length;
        if (count <= 0)
            return [0, 0, 0, 0, 1.0];
        let index = monitor;
        if (index < 0 || index >= count)
            index = Main.layoutManager.primaryIndex;
        const area = Main.layoutManager.getWorkAreaForMonitor(index);
        const mon = Main.layoutManager.monitors[index];
        const scale = mon?.geometry_scale ?? global.display.get_monitor_scale(index) ?? 1.0;
        return [area.x, area.y, area.width, area.height, Number(scale) || 1.0];
    }

    GetPointer() {
        const [x, y] = global.get_pointer();
        return [Math.round(x), Math.round(y)];
    }

    PlaceWindow(pid, title, x, y, above, sticky) {
        const matches = allWindows().filter(win => isClassroomWindow(win, pid, title));
        if (!matches.length)
            return false;
        const win = matches[matches.length - 1];
        if (above && !win.is_above())
            win.make_above();
        if (sticky && !win.is_on_all_workspaces())
            win.stick();
        win.move_frame(false, x, y);
        return true;
    }

    ActivateWindow(wmClass, pid) {
        const candidates = allWindows().filter(win => matchesTarget(win, wmClass, pid));
        if (!candidates.length)
            return false;
        const win = candidates.find(w => !w.minimized) || candidates[0];
        const ts = global.get_current_time();
        if (win.minimized)
            win.unminimize();
        const workspace = win.get_workspace();
        if (workspace && workspace !== global.workspace_manager.get_active_workspace())
            workspace.activate(ts);
        win.activate(ts);
        return true;
    }
}
