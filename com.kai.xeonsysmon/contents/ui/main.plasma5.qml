import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore

Item {
    id: root

    property var coreData: []
    property var coreOrder: []
    property real cpuPercent: 0
    property var cpuTemps: []
    property var ramData: ({ "percent": 0, "used_gb": 0, "total_gb": 0, "used_mb": 0, "total_mb": 0 })
    property var vramData: ({ "percent": 0, "used_mb": 0, "total_mb": 0 })

    Plasmoid.icon: "org.kde.ksysguard"
    Plasmoid.toolTipMainText: "Xeon System Monitor"
    Plasmoid.toolTipSubText: {
        var s = "Kerne: " + root.coreData.length;
        if (root.ramData && root.ramData.percent !== undefined) {
            s += "\nRAM: " + root.ramData.percent + " %";
        }
        if (root.vramData && root.vramData.percent !== undefined) {
            s += "\nVRAM: " + root.vramData.percent + " %";
        }
        return s;
    }

    PlasmaCore.DataSource {
        id: sysmonData
        engine: "executable"
        connectedSources: []

        onNewData: {
            var d = data;
            console.log("Xeon: newData source=" + sourceName + " d=" + (d ? "ok" : "null"));
            if (d) {
                console.log("Xeon: exit=" + d["exit code"] + " stdout=" + (d["stdout"] ? d["stdout"].substr(0, 120) : "<empty>"));
                if (d["stderr"]) {
                    console.log("Xeon: stderr=" + d["stderr"]);
                }
            }
            if (!d || d["exit code"] !== 0) {
                disconnectSource(sourceName);
                return;
            }
            try {
                var payload = JSON.parse(d["stdout"]);
                root.coreData = payload.cores;
                root.coreOrder = payload.core_order;
                root.cpuTemps = payload.cpu_temps || [];
                root.ramData = payload.ram;
                root.vramData = payload.vram;
                var sum = 0;
                for (var i = 0; i < root.coreData.length; i++) {
                    sum += root.coreData[i];
                }
                root.cpuPercent = root.coreData.length ? (sum / root.coreData.length) : 0;
                console.log("Xeon: parsed " + root.coreData.length + " cores");
            } catch (e) {
                console.log("Xeon: parse error: " + e);
            }
            disconnectSource(sourceName);
        }

        function update() {
            var url = "" + Qt.resolvedUrl("../code/collect.py");
            url = url.replace(/^file:\/\//, "");
            var cmd = "python3 " + url;
            console.log("Xeon: running " + cmd);
            connectSource(cmd);
        }
    }

    Timer {
        id: pollTimer
        interval: 1000
        running: true
        repeat: true
        onTriggered: sysmonData.update()
        Component.onCompleted: sysmonData.update()
    }

    Plasmoid.compactRepresentation: CompactRepresentation {}
    Plasmoid.fullRepresentation: FullRepresentation {}
}
