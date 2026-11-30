import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper app per screen: a 200px strip at the bottom center of each screen's frame.
// Right click: popup to choose the app of that screen (none, swaybg,
// linux-wallpaperengine); a click saves it and closes. Only the choice is saved for now,
// nothing is started; hover does nothing yet.
// Saved in ../wallpaper/config, one "<screen> <app>" line per screen; screens without a
// line are none, lines of unplugged screens stay.
Scope {
    id: wallpaper
    readonly property var apps: ["none", "swaybg", "linux-wallpaperengine"]

    FileView {
        id: file
        path: Quickshell.shellPath("../wallpaper/config")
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
    function choose(screen, app) {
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

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenWallpaper
            required property ShellScreen modelData
            readonly property string current: wallpaper.choice(modelData.name)

            EdgeStrip {
                id: strip
                screen: screenWallpaper.modelData
                bottom: true
                active: popup.visible
                onRightClicked: popup.toggle()
            }

            BarPopup {
                id: popup
                target: strip.item
                south: true

                Column {
                    padding: 4
                    spacing: 2

                    // Width of the longest name
                    TextMetrics {
                        id: metrics
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        text: wallpaper.apps.reduce((a, b) => a.length >= b.length ? a : b)
                    }

                    Repeater {
                        model: wallpaper.apps

                        // Chosen: turquoise; others: 1px border on hover
                        Rectangle {
                            id: row
                            required property string modelData
                            readonly property bool chosen: modelData === screenWallpaper.current

                            width: Math.ceil(metrics.width) + 12
                            height: 22
                            radius: Theme.hoverRadius
                            color: chosen ? Theme.turquoise : "black"
                            border.color: Theme.turquoise
                            border.width: area.containsMouse && !chosen ? 1 : 0

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 6
                                color: row.chosen ? "black" : Theme.turquoise
                                text: row.modelData
                            }

                            MouseArea {
                                id: area
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    wallpaper.choose(screenWallpaper.modelData.name, row.modelData);
                                    popup.visible = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
