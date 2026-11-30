import QtQuick
import Quickshell

// 200px strip on the screen frame's right line (default) or bottom line, used by the
// dock and the wallpaper choice. Anchored to that edge only, so mango centers it on
// the line. Purple, turquoise while `active` (its popup is open).
// Popups attach to `item` (BarPopup target); `screen` must be set.
PanelWindow {
    id: strip
    property bool bottom: false
    property bool active: false
    readonly property Item item: stripItem
    readonly property bool hovered: stripHover.hovered

    signal rightClicked()

    anchors.right: !bottom
    anchors.bottom: bottom
    // Respect the bar, reserve nothing
    exclusionMode: ExclusionMode.Normal
    implicitWidth: bottom ? 200 : Theme.frameWidth
    implicitHeight: bottom ? Theme.frameWidth : 200
    color: active ? Theme.turquoise : Theme.purple

    Item {
        id: stripItem
        anchors.fill: parent

        HoverHandler {
            id: stripHover
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: strip.rightClicked()
        }
    }
}
