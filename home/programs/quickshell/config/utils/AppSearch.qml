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
