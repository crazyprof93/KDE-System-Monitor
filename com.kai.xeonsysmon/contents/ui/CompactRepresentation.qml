import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore

MouseArea {
    id: compact

    Layout.preferredWidth: 320
    Layout.preferredHeight: 46
    Layout.fillHeight: true
    Layout.maximumHeight: 96

    acceptedButtons: Qt.LeftButton
    onClicked: Plasmoid.expanded = !Plasmoid.expanded

    function heatColor(p) {
        return Qt.hsva(0.33 * (1 - Math.min(p, 100) / 100), 1, 1, 1);
    }

    function barWidth() {
        return Math.max(3, compact.height / 18);
    }

    function bigBarWidth() {
        return Math.max(3, compact.height / 14);
    }

    function labelSize() {
        return Math.max(5, Math.min(16, compact.height / 3.5));
    }

    RowLayout {
        id: mainRow
        anchors.fill: parent
        spacing: PlasmaCore.Units.smallSpacing

        Rectangle {
            id: barFrame
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: bars.childrenRect.width + 2
            color: "transparent"
            border.color: PlasmaCore.Theme.textColor
            border.width: 1
            radius: 2
            clip: true

            Row {
                id: bars
                x: 1
                y: 1
                height: parent.height - 2
                spacing: 2

                Repeater {
                    model: root.coreData.length
                    Rectangle {
                        width: compact.barWidth()
                        height: parent.height
                        color: "transparent"

                        Rectangle {
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                            }
                            height: parent.height * (root.coreData[index] / 100)
                            color: compact.heatColor(root.coreData[index])
                        }
                    }
                }

                Rectangle {
                    width: compact.bigBarWidth()
                    height: parent.height
                    color: "transparent"

                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: parent.height * (root.ramData.percent / 100)
                        color: Qt.rgba(0.2, 0.6, 1, 1)
                    }
                }

                Rectangle {
                    width: compact.bigBarWidth()
                    height: parent.height
                    color: "transparent"

                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: parent.height * (root.vramData.percent / 100)
                        color: Qt.rgba(1, 0.5, 0, 1)
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            Text {
                text: "CPU: " + root.cpuPercent.toFixed(0) + " %  |  " + (root.cpuTemps.length ? root.cpuTemps.map(function(t) { return t.toFixed(0); }).join(" / ") : "n/a") + " °C"
                color: PlasmaCore.Theme.textColor
                font.pointSize: compact.labelSize()
                verticalAlignment: Text.AlignVCenter
                Layout.fillHeight: true
            }

            Text {
                text: "RAM: " + root.ramData.used_gb.toFixed(2) + " / " + root.ramData.total_gb.toFixed(2) + " GB"
                color: PlasmaCore.Theme.textColor
                font.pointSize: compact.labelSize()
                verticalAlignment: Text.AlignVCenter
                Layout.fillHeight: true
            }

            Text {
                text: "VRAM: " + root.vramData.used_mb + " / " + root.vramData.total_mb + " MB"
                color: PlasmaCore.Theme.textColor
                font.pointSize: compact.labelSize()
                verticalAlignment: Text.AlignVCenter
                Layout.fillHeight: true
            }
        }
    }
}
