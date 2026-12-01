import QtQuick
import QtQuick.Effects

// Thumbnail row of the wallpaper hover popup (Wallpaper.qml): entries [{ name, image }],
// image a file URL ("" = none, the name is shown instead). 160x90, cropped to fill,
// rounded, 1px turquoise border on hover; a click emits clicked(name).
// Wider than maxWidth: scrolls with the mouse wheel (one notch = one thumbnail,
// touchpads by pixels), a thin bar above the row shows the visible part. scrollX is
// reset by the owner when the popup opens.
Item {
    id: row
    property var entries: []
    property int maxWidth: 100000
    property real scrollX: 0
    readonly property int cellWidth: 160
    readonly property int cellHeight: 90
    readonly property int spacing: 4
    readonly property int padding: 4
    readonly property int slot: cellWidth + spacing

    readonly property int contentWidth: Math.max(0, entries.length * slot - spacing)
    readonly property int viewWidth: Math.min(contentWidth, maxWidth - 2 * padding)
    readonly property real maxScroll: Math.max(0, contentWidth - viewWidth)
    readonly property real scroll: Math.max(0, Math.min(scrollX, maxScroll))

    signal clicked(string name)

    width: viewWidth + 2 * padding
    height: cellHeight + 2 * padding

    // Rounded shape the thumbnails are cut to
    Rectangle {
        id: mask
        visible: false
        layer.enabled: true
        width: row.cellWidth
        height: row.cellHeight
        radius: Theme.hoverRadius
    }

    // Scroll indicator in the padding above the row, only when scrollable
    Rectangle {
        visible: row.maxScroll > 0
        x: row.padding + row.scroll / row.contentWidth * row.viewWidth
        y: 1
        width: row.viewWidth * row.viewWidth / row.contentWidth
        height: 2
        radius: 1
        color: Theme.turquoise
    }

    Item {
        id: viewport
        x: row.padding
        y: row.padding
        width: row.viewWidth
        height: row.cellHeight
        clip: true

        WheelHandler {
            onWheel: event => {
                const pixels = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y;
                const delta = pixels !== 0 ? pixels : event.angleDelta.y / 120 * row.slot;
                row.scrollX = Math.max(0, Math.min(row.scroll - delta, row.maxScroll));
            }
        }

        Repeater {
            model: row.entries

            Item {
                id: tile
                required property var modelData
                required property int index

                x: index * row.slot - row.scroll
                width: row.cellWidth
                height: row.cellHeight

                Image {
                    id: thumbnail
                    anchors.fill: parent
                    source: tile.modelData.image
                    sourceSize.width: row.cellWidth
                    sourceSize.height: row.cellHeight
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: mask
                        // Smooth (antialiased) mask edge
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }
                }

                // No (readable) image: the name instead
                StyledText {
                    visible: thumbnail.status !== Image.Ready
                    anchors.fill: parent
                    anchors.margins: 4
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    text: tile.modelData.name
                }

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    radius: Theme.hoverRadius
                    border.color: Theme.turquoise
                    border.width: area.containsMouse ? 1 : 0
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    // Thumbnails scrolled out of view take no mouse input
                    enabled: tile.x + row.cellWidth > 0 && tile.x < viewport.width
                    hoverEnabled: true
                    onClicked: row.clicked(tile.modelData.name)
                }
            }
        }
    }
}
