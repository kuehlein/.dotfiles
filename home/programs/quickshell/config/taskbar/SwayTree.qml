pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/* [nixos fork] Sway window tree.
 *
 * Quickshell.I3 gives us the workspace list + focus, but not which windows
 * live on each workspace, nor what's hidden in the scratchpad. We read that
 * from `swaymsg -t get_tree` and refresh on every window/workspace event.
 */
Singleton {
    id: root

    // Flat list of windows on normal workspaces.
    //   { ws:int, appId:string, title:string, conId:int, focused:bool }
    property var windows: []
    // Windows hidden in the global scratchpad: { appId, title, conId }.
    property var scratchpad: []
    // Title of the currently focused window (shown on the active ws tab).
    property string focusedTitle: ""
    // con_id of the last focused window. Sticky: NOT cleared when a refresh finds
    // no focused view (e.g. while a bar popup holds the keyboard), so a bar menu
    // can hand focus back to the window you were in. See SysTray langMenu.
    property int focusedConId: -1

    // Windows on a given workspace number (used by the workspace tabs).
    function windowsFor(wsNum) {
        var out = [];
        for (var i = 0; i < windows.length; i++)
            if (windows[i].ws === wsNum)
                out.push(windows[i]);
        return out;
    }

    function _appId(node) {
        if (node.app_id)
            return node.app_id;
        if (node.window_properties && node.window_properties.class)
            return node.window_properties.class;
        return "";
    }
    function _isWindow(node) {
        return (node.app_id !== undefined && node.app_id !== null)
            || (node.window_properties !== undefined && node.window_properties !== null);
    }

    function _collect(node, wsNum, wins, scratch) {
        if (node.type === "workspace") {
            if (node.name === "__i3_scratch") {
                var sk = (node.floating_nodes || []).concat(node.nodes || []);
                for (var a = 0; a < sk.length; a++)
                    root._gatherScratch(sk[a], scratch);
                return; // scratchpad windows aren't on a real workspace
            }
            wsNum = node.num;
        } else if (root._isWindow(node) && wsNum !== undefined && wsNum >= 0) {
            var id = root._appId(node);
            wins.push({
                ws: wsNum,
                appId: id,
                title: node.name || id || "",
                conId: node.id,
                focused: node.focused === true
            });
            if (node.focused === true) {
                root.focusedTitle = node.name || id || "";
                root.focusedConId = node.id; // sticky (see property decl), so not reset in _parse
            }
        }
        var kids = (node.nodes || []).concat(node.floating_nodes || []);
        for (var i = 0; i < kids.length; i++)
            root._collect(kids[i], wsNum, wins, scratch);
    }
    function _gatherScratch(node, scratch) {
        if (root._isWindow(node)) {
            var id = root._appId(node);
            scratch.push({ appId: id, title: node.name || id || "", conId: node.id });
        }
        var kids = (node.nodes || []).concat(node.floating_nodes || []);
        for (var i = 0; i < kids.length; i++)
            root._gatherScratch(kids[i], scratch);
    }

    function _parse(text) {
        if (!text || text.length === 0)
            return;
        var tree;
        try {
            tree = JSON.parse(text);
        } catch (e) {
            return;
        }
        var wins = [];
        var scratch = [];
        root.focusedTitle = "";
        root._collect(tree, undefined, wins, scratch);
        root.windows = wins;
        root.scratchpad = scratch;
    }

    function refresh() {
        if (!treeProc.running)
            treeProc.running = true;
    }

    // One-shot tree reader, re-run on every sway event.
    Process {
        id: treeProc
        command: ["swaymsg", "-t", "get_tree", "-r"]
        stdout: StdioCollector {
            onStreamFinished: root._parse(this.text)
        }
    }

    // Long-lived subscription; each event line triggers a refresh.
    Process {
        id: subProc
        running: true
        command: ["swaymsg", "-t", "subscribe", "-m", "[\"window\",\"workspace\"]"]
        stdout: SplitParser {
            onRead: root.refresh()
        }
    }

    Component.onCompleted: root.refresh()
}
