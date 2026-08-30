import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 2.0 as PlasmaComponents

Item {
    id: full

    implicitWidth: 480
    implicitHeight: layout.implicitHeight + PlasmaCore.Units.smallSpacing * 2

    function heatColor(p) {
        return Qt.hsva(0.33 * (1 - Math.min(p, 100) / 100), 1, 1, 1);
    }

    function coreName(index) {
        if (root.coreOrder.length > index) {
            var pkg = root.coreOrder[index][0];
            var coreIndex = 0;
            for (var i = 0; i < index; i++) {
                if (root.coreOrder[i][0] === pkg) {
                    coreIndex++;
                }
            }
            return ("P" + pkg + " C" + coreIndex).padStart(8, " ");
        }
        return "Core " + index;
    }

    ColumnLayout {
        id: layout
        anchors {
            fill: parent
            margins: PlasmaCore.Units.smallSpacing
        }
        spacing: PlasmaCore.Units.smallSpacing

        PlasmaComponents.Label {
            text: "Physische Kerne (2 × Xeon E5-2697 v4)"
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        RowLayout {
            id: coreRows
            Layout.fillWidth: true
            spacing: PlasmaCore.Units.smallSpacing * 2

            readonly property int half: Math.floor(root.coreData.length / 2)

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: PlasmaCore.Units.smallSpacing

                Repeater {
                    model: coreRows.half
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: PlasmaCore.Units.smallSpacing

                        PlasmaComponents.Label {
                            text: full.coreName(index)
                            font.family: "monospace"
                            Layout.preferredWidth: 70
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 12
                            color: PlasmaCore.Theme.backgroundColor
                            radius: 2

                            Rectangle {
                                anchors {
                                    left: parent.left
                                    top: parent.top
                                    bottom: parent.bottom
                                }
                                width: parent.width * (root.coreData[index] / 100)
                                color: full.heatColor(root.coreData[index])
                                radius: 2
                            }
                        }

                        PlasmaComponents.Label {
                            text: root.coreData[index].toFixed(0) + " %"
                            Layout.preferredWidth: 35
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: PlasmaCore.Units.smallSpacing

                Repeater {
                    model: coreRows.half
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: PlasmaCore.Units.smallSpacing

                        PlasmaComponents.Label {
                            text: full.coreName(index + coreRows.half)
                            font.family: "monospace"
                            Layout.preferredWidth: 70
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 12
                            color: PlasmaCore.Theme.backgroundColor
                            radius: 2

                            Rectangle {
                                anchors {
                                    left: parent.left
                                    top: parent.top
                                    bottom: parent.bottom
                                }
                                width: parent.width * (root.coreData[index + coreRows.half] / 100)
                                color: full.heatColor(root.coreData[index + coreRows.half])
                                radius: 2
                            }
                        }

                        PlasmaComponents.Label {
                            text: root.coreData[index + coreRows.half].toFixed(0) + " %"
                            Layout.preferredWidth: 35
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }
        }

        PlasmaComponents.Label {
            text: "RAM: " + root.ramData.used_gb.toFixed(2) + " / " + root.ramData.total_gb.toFixed(2) + " GB"
            font.bold: true
        }

        PlasmaComponents.ProgressBar {
            value: root.ramData.percent / 100
            Layout.fillWidth: true
        }

        PlasmaComponents.Label {
            text: "VRAM: " + root.vramData.used_mb + " / " + root.vramData.total_mb + " MB"
            font.bold: true
        }

        PlasmaComponents.ProgressBar {
            value: root.vramData.percent / 100
            Layout.fillWidth: true
        }

        PlasmaComponents.Label {
            text: "CPU-Temperatur: " + (root.cpuTemps.length ? root.cpuTemps.map(function(t) { return t.toFixed(1); }).join(" / ") : "n/a") + " °C"
            font.bold: true
        }
    }
}
