import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper per screen: a 200px strip at the bottom center of each screen's frame.
// Right click: popup to choose the app of that screen (none, swaybg,
//   linux-wallpaperengine); a click switches and closes.
// Hover: like the dock, a non-grabbing popup that stays while the mouse is on the strip
//   or the popup and closes 300ms after it left both:
//   none: the same app list; a click switches, then the popup shows that app's row
//   swaybg: the images in ../wallpaper/swaybg in a row, a click sets one
//   linux-wallpaperengine: the folders in ../wallpaper/wallpaperengine/projects with
//     their preview, a click sets one
// Switching the app saves it and sets a random wallpaper of the new app (none removes it).
// At startup and for an added screen, the chosen app's script runs with --start: random
// wallpaper after a login, the running one stays after a Quickshell reload.
// The scripts are in ../wallpaper/scripts. The choice is saved in ../wallpaper/config,
// one "<screen> <app>" line per screen; screens without a line are none, lines of
// unplugged screens stay.
Scope {
    id: wallpaper
    readonly property var apps: ["none", "swaybg", "linux-wallpaperengine"]
    readonly property var scripts: ({
            "none": "none.sh",
            "swaybg": "swaybg.sh",
            "linux-wallpaperengine": "wallpaperengine.sh"
        })
    // .config/wallpaper
    readonly property string dir: Quickshell.shellDir.replace(/\/[^\/]+$/, "") + "/wallpaper"
    readonly property string swaybgDir: dir + "/swaybg"
    readonly property string projectsDir: dir + "/wallpaperengine/projects"

    // Wallpapers of both apps, read again whenever a hover popup opens: [{ name, image }]
    property var swaybgEntries: []
    property var engineEntries: []

    FileView {
        id: file
        path: wallpaper.dir + "/config"
        // The choices are needed right at startup
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    // Screen of a line without its comment, "" for comment and empty lines
    function lineScreen(line) {
        return line.replace(/#.*/, "").trim().split(/\s+/)[0];
    }

    // { "eDP-1": "swaybg" }
    readonly property var choices: {
        const result = {};
        for (const line of file.text().split("\n")) {
            const fields = line.replace(/#.*/, "").trim().split(/\s+/);
            if (fields.length === 2)
                result[fields[0]] = fields[1];
        }
        return result;
    }

    function choice(screen) {
        return choices[screen] ?? "none";
    }

    // Replaces the screen's line in place (or adds it at the end), keeps comments and
    // the other screens
    function save(screen, app) {
        const lines = file.text().split("\n");
        while (lines.length > 0 && lines[lines.length - 1].trim() === "")
            lines.pop();
        const i = lines.findIndex(l => lineScreen(l) === screen);
        if (i >= 0)
            lines[i] = `${screen} ${app}`;
        else
            lines.push(`${screen} ${app}`);
        file.setText(lines.join("\n") + "\n");
    }

    // Runs an app's script, e.g. run("swaybg", ["eDP-1", "mountains.jpg"])
    function run(app, args) {
        Quickshell.execDetached([`${dir}/scripts/${scripts[app]}`].concat(args));
    }

    // Saves a different app and sets a random wallpaper of it (none: removes it)
    function switchApp(screen, app) {
        if (choice(screen) === app)
            return;
        save(screen, app);
        run(app, [screen]);
    }

    // File URL of a path (names may contain spaces, # or ?)
    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function refresh() {
        swaybgList.exec({
            command: ["find", swaybgDir, "-maxdepth", "1", "-type", "f",
                "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", ")",
                "-printf", "%f\\n"]
        });
        engineList.exec({
            // "<folder>\t<preview file from project.json>" per folder with a project.json
            command: ["sh", "-c", `for d in "$1"/*/; do
                    [ -f "$d/project.json" ] || continue
                    printf '%s\\t%s\\n' "$(basename "$d")" "$(jq -r '.preview // empty' "$d/project.json" 2>/dev/null)"
                done`, "sh", projectsDir]
        });
    }

    Process {
        id: swaybgList
        stdout: StdioCollector {
            onStreamFinished: wallpaper.swaybgEntries = text.split("\n").filter(n => n !== "")
                .sort((a, b) => a.localeCompare(b))
                .map(n => ({ name: n, image: wallpaper.fileUrl(`${wallpaper.swaybgDir}/${n}`) }))
        }
    }

    Process {
        id: engineList
        stdout: StdioCollector {
            onStreamFinished: wallpaper.engineEntries = text.split("\n").filter(l => l !== "")
                .map(l => l.split("\t"))
                .sort((a, b) => a[0].localeCompare(b[0]))
                .map(([n, preview]) => ({
                    name: n,
                    image: preview ? wallpaper.fileUrl(`${wallpaper.projectsDir}/${n}/${preview}`) : ""
                }))
        }
    }

    // List of the apps; the chosen one turquoise, others a 1px border on hover
    component AppList: Column {
        id: list
        required property var apps
        required property string current
        signal picked(string app)

        padding: 4
        spacing: 2

        // Width of the longest name
        TextMetrics {
            id: metrics
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            text: list.apps.reduce((a, b) => a.length >= b.length ? a : b)
        }

        Repeater {
            model: list.apps

            Rectangle {
                id: entry
                required property string modelData
                readonly property bool chosen: modelData === list.current

                width: Math.ceil(metrics.width) + 12
                height: 22
                radius: Theme.hoverRadius
                color: chosen ? Theme.turquoise : "black"
                border.color: Theme.turquoise
                border.width: area.containsMouse && !chosen ? 1 : 0

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 6
                    color: entry.chosen ? "black" : Theme.turquoise
                    text: entry.modelData
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: list.picked(entry.modelData)
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenWallpaper
            required property ShellScreen modelData
            readonly property string name: modelData.name
            readonly property string current: wallpaper.choice(name)

            // Login, Quickshell reload or added screen: the script keeps a running wallpaper
            Component.onCompleted: {
                if (current !== "none")
                    wallpaper.run(current, ["--start", name]);
            }

            EdgeStrip {
                id: strip
                screen: screenWallpaper.modelData
                bottom: true
                active: popup.visible || hover.visible

                onHoveredChanged: {
                    if (hovered && !popup.visible && !hover.visible) {
                        wallpaper.refresh();
                        images.scrollX = 0;
                        hover.visible = true;
                    }
                }

                // The app list replaces the hover popup: shown first, the other hidden a
                // moment later, so the swap is not visible
                onRightClicked: {
                    if (popup.visible) {
                        popup.visible = false;
                    } else {
                        popup.visible = true;
                        hideHover.start();
                    }
                }
            }

            Timer {
                id: hideHover
                interval: 100
                onTriggered: hover.visible = false
            }

            // The hover popup closes 300ms after the mouse left the strip and the popup
            Timer {
                interval: 300
                running: hover.visible && !popup.visible && !strip.hovered && !hover.hovered
                onTriggered: hover.visible = false
            }

            // Right click: choose the app
            BarPopup {
                id: popup
                target: strip.item
                south: true

                AppList {
                    apps: wallpaper.apps
                    current: screenWallpaper.current
                    onPicked: app => {
                        wallpaper.switchApp(screenWallpaper.name, app);
                        popup.visible = false;
                    }
                }
            }

            // Hover: the app list (none) or the chosen app's wallpapers
            BarPopup {
                id: hover
                target: strip.item
                south: true
                grab: false

                Column {
                    AppList {
                        visible: screenWallpaper.current === "none"
                        apps: wallpaper.apps
                        current: screenWallpaper.current
                        onPicked: app => wallpaper.switchApp(screenWallpaper.name, app)
                    }

                    WallpaperRow {
                        id: images
                        readonly property bool engine: screenWallpaper.current === "linux-wallpaperengine"
                        visible: screenWallpaper.current !== "none" && entries.length > 0
                        entries: engine ? wallpaper.engineEntries : wallpaper.swaybgEntries
                        maxWidth: screenWallpaper.modelData.width - 4 * Theme.frameRadius - Theme.frameWidth
                        onClicked: name => wallpaper.run(screenWallpaper.current, [screenWallpaper.name, name])
                    }

                    StyledText {
                        visible: screenWallpaper.current !== "none" && images.entries.length === 0
                        padding: 6
                        text: images.engine ? "No wallpapers in wallpaper/wallpaperengine/projects/"
                            : "No wallpapers in wallpaper/swaybg/"
                    }
                }
            }
        }
    }
}
