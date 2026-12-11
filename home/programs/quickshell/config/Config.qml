pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Active theme is "chicago95", whose palette is generated from
    // /etc/nixos/theme.nix into chicago95-theme.json (loaded by the FileView near
    // the end of this file). There is no runtime theme picker; "default" is only a
    // fallback, used if the selected theme key is ever missing.
    property var colors: themes[themes[settings.currentTheme] == null ? 'default' : settings.currentTheme]
    property var themes: {
        // [nixos] Win95 theme — colors generated from /etc/nixos/theme.nix into
        // chicago95-theme.json, loaded by the marked FileView near the end of
        // this file. This is the active theme (settings.json currentTheme).
        "chicago95": chicago95ThemeAdapter.theme,
        "default": {
            "base": "#d8d8d8",
            "shadow": "#9b9b9b",
            "highlight": "#efefef",
            "urgent": "#ff723e",
            "accent": "#207874",
            "text": "#000000",
            "outline": "#000000",
            "outlineGradientFade": "#161616",
            "defaultWallpaperPath": ""
        }
    }

    enum SystemPopup {
        Startmenu,
        AppLauncher,
        None
    }

    property bool openSettingsWindow: false
    property bool openKeymapsWindow: false // the desktop "Keymaps" launcher toggles this

    property alias settings: settingsJsonAdapter.settings
    FileView {
        path: Qt.resolvedUrl("./settings.json")
        // when changes are made on disk, reload the file's content
        watchChanges: true
        onFileChanged: reload()
        // when changes are made to properties in the adapter, save them
        onAdapterUpdated: writeAdapter()

        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound) {
                writeAdapter();
            }
        }

        JsonAdapter {
            id: settingsJsonAdapter
            property JsonObject settings: JsonObject {
                property string version: "0.1"
                property bool militaryTimeClockFormat: false // 12-hour clock; true = 24-hour
                property string systemProfileImageSource: "/home/username/Pictures/system_profile_picture.png"
                property string currentTheme: "chicago95"
                property bool setWallpaperToThemeWallpaper: true
                property JsonObject execCommands: JsonObject {
                    property string terminal: "kitty"
                    property string files: "nemo"
                }
                property JsonObject systemDetails: JsonObject {
                    property string osName: "Linux Distro"
                    property string osVersion: "Distro Version"
                    property string ram: "Ram"
                    property string cpu: "CPU Name"
                    property string gpu: "GPU Name"
                }
                property JsonObject bar: JsonObject {
                    property int fontSize: 12
                    property int trayIconSize: 16
                }

                onCurrentThemeChanged: {
                    console.info("Updated theme to: " + currentTheme);
                }
            }
        }
    }

    // [nixos] Win95 palette, generated from /etc/nixos/theme.nix (single source
    // of truth) into chicago95-theme.json by home/programs/quickshell/default.nix.
    // Defaults below are the upstream 'default' colors — a visible fallback if
    // the generated file is ever missing.
    FileView {
        path: Qt.resolvedUrl("./chicago95-theme.json")
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: chicago95ThemeAdapter
            property JsonObject theme: JsonObject {
                property string base: "#d8d8d8"
                property string shadow: "#9b9b9b"
                property string highlight: "#efefef"
                property string urgent: "#ff723e"
                property string accent: "#207874"
                property string text: "#000000"
                property string outline: "#000000"
                property string outlineGradientFade: "#161616"
                property string defaultWallpaperPath: ""
            }
        }
    }
}
