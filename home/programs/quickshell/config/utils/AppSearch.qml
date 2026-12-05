pragma Singleton
import Quickshell

Singleton {

    readonly property list<DesktopEntry> list: Array.from(DesktopEntries.applications.values).sort((a, b) => a.name.localeCompare(b.name))

    readonly property var preppedNames: list.map(a => ({
                name: Fuzzy.prepare(`${a.name} `),
                entry: a
            }))

    readonly property var preppedIcons: list.map(a => ({
                name: Fuzzy.prepare(`${a.icon} `),
                entry: a
            }))

    function fuzzyQuery(search: string): var { // Idk why list<DesktopEntry> doesn't work
        return Fuzzy.go(search, preppedNames, {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry;
        });
    }

    function getIcon(iconName) {
        if (!iconName || iconName.length == 0)
            return false;
        return Quickshell.iconPath(iconName, true);
    }

    // [nixos fork] Desktop apps grouped into Win95 Start-menu categories, from
    // each entry's freedesktop Categories. Returns an ordered array of
    // { category, apps: [DesktopEntry] }, each app list sorted by name. Used by
    // the Start menu's Programs cascade.
    function programsByCategory() {
        var map = {
            Development: "Development",
            Network: "Internet", WebBrowser: "Internet", Email: "Internet",
            Graphics: "Graphics",
            AudioVideo: "Multimedia", Audio: "Multimedia", Video: "Multimedia",
            Office: "Office",
            Game: "Games",
            Utility: "Accessories",
            System: "System", TerminalEmulator: "System", FileManager: "System",
            Settings: "Settings"
        };
        var order = ["Accessories", "Development", "Internet", "Graphics", "Multimedia", "Office", "Games", "System", "Settings", "Other"];
        var buckets = {};
        var apps = Array.from(DesktopEntries.applications.values).filter(a => a && !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name));
        for (var i = 0; i < apps.length; i++) {
            var app = apps[i];
            var cat = "Other";
            var cs = app.categories || [];
            for (var j = 0; j < cs.length; j++) {
                if (map[cs[j]]) {
                    cat = map[cs[j]];
                    break;
                }
            }
            if (!buckets[cat])
                buckets[cat] = [];
            buckets[cat].push(app);
        }
        var out = [];
        for (var k = 0; k < order.length; k++) {
            if (buckets[order[k]])
                out.push({ category: order[k], apps: buckets[order[k]] });
        }
        return out;
    }

    // [nixos fork] Resolve an icon path from a window app_id / X11 class, with a
    // lowercase fallback. Returns "" when nothing matches (check=true). Used by
    // the workspace tabs to label windows.
    function iconFor(appId) {
        if (!appId || appId.length === 0)
            return "";
        var p = Quickshell.iconPath(appId, true);
        if (p && p.length > 0)
            return p;
        p = Quickshell.iconPath(appId.toLowerCase(), true);
        if (p && p.length > 0)
            return p;
        return "";
    }
}
