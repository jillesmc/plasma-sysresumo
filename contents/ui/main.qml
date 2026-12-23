import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons

// System summary: icon in the panel, popup with CPU, memory, disk, temperatures, GPU.
// Theme rules: colors only from Kirigami.Theme, sizes from Kirigami.Units,
// numbers/bytes via Qt.locale() / KCoreAddons.Format.
PlasmoidItem {
    id: root

    property var payload: null
    property string errorText: ""

    readonly property var locale: Qt.locale()
    readonly property string cpuText: payload ? fmtPercent(payload.cpu.percent) : "–"

    readonly property string backendCommand: "python3 '"
        + decodeURIComponent(Qt.resolvedUrl("../code/backend.py").toString().replace(/^file:\/\//, ""))
        + "'"

    function fmtPercent(v) { return i18nc("percentage", "%1%", Number(v).toLocaleString(locale, "f", 0)); }
    function fmtBytes(v) { return KCoreAddons.Format.formatByteSize(v, 1); }
    function fmtTemp(v) { return i18nc("degrees Celsius", "%1 °C", Number(v).toLocaleString(locale, "f", 0)); }
    function ratio(used, total) { return total > 0 ? used / total : 0; }
    function tempColor(v) {
        if (v >= 90) return Kirigami.Theme.negativeTextColor;
        if (v >= 75) return Kirigami.Theme.neutralTextColor;
        return Kirigami.Theme.textColor;
    }

    toolTipMainText: Plasmoid.title
    toolTipSubText: errorText !== "" ? errorText
        : payload ? i18n("CPU %1 · RAM %2 de %3", cpuText, fmtBytes(payload.memory.used), fmtBytes(payload.memory.total))
        : i18n("Carregando…")

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Atualizar agora")
            icon.name: "view-refresh"
            onTriggered: root.refresh()
        }
    ]

    function refresh() { executable.connectSource(backendCommand); }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (data["exit code"] !== 0) {
                root.errorText = (data["stderr"] || i18n("O backend terminou com código %1", data["exit code"])).trim();
                return;
            }
            try {
                root.payload = JSON.parse(data["stdout"]);
                root.errorText = "";
            } catch (e) {
                root.errorText = i18n("Saída inválida do backend: %1", String(e));
            }
        }
    }

    Timer {
        interval: Math.max(1, Plasmoid.configuration.interval) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // One labelled usage bar: "Title ........ detail" + themed progress bar.
    component UsageRow: ColumnLayout {
        id: usageRow
        property string title
        property string detail
        property real value: 0
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Label { text: usageRow.title; Layout.fillWidth: true; elide: Text.ElideRight }
            PlasmaComponents3.Label { text: usageRow.detail; color: Kirigami.Theme.disabledTextColor }
        }
        PlasmaComponents3.ProgressBar {
            Layout.fillWidth: true
            from: 0
            to: 1
            value: usageRow.value
        }
    }

    component ValueRow: RowLayout {
        id: valueRow
        property string title
        property string value
        property color valueColor: Kirigami.Theme.textColor
        Layout.fillWidth: true
        PlasmaComponents3.Label { text: valueRow.title; Layout.fillWidth: true; elide: Text.ElideRight }
        PlasmaComponents3.Label { text: valueRow.value; color: valueRow.valueColor; font.bold: true }
    }

    compactRepresentation: MouseArea {
        id: compact

        readonly property bool showText: Plasmoid.configuration.showText
                                         && Plasmoid.formFactor === PlasmaCore.Types.Horizontal

        Layout.minimumWidth: showText ? compactRow.implicitWidth : -1
        Layout.preferredWidth: Layout.minimumWidth
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: root.expanded = !root.expanded
        Accessible.name: Plasmoid.title
        Accessible.role: Accessible.Button

        RowLayout {
            id: compactRow
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.fillHeight: true
                Layout.fillWidth: !compact.showText
                Layout.preferredWidth: height
                source: root.errorText !== "" ? "dialog-warning" : Plasmoid.icon
                active: compact.containsMouse
            }
            PlasmaComponents3.Label {
                visible: compact.showText
                text: root.cpuText
                Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    fullRepresentation: PlasmaExtras.Representation {
        id: full

        // Size to the content so nothing is clipped; Plasma positions the popup
        // next to the icon and keeps it on screen. ScrollView covers tiny screens.
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        Layout.preferredHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
                                + (header ? header.implicitHeight : 0)
        collapseMarginsHint: true

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 2
                    text: Plasmoid.title
                    elide: Text.ElideRight
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "view-refresh"
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    text: i18n("Atualizar agora")
                    onClicked: root.refresh()
                    PlasmaComponents3.ToolTip.text: text
                    PlasmaComponents3.ToolTip.visible: hovered
                }
            }
        }

        PlasmaComponents3.ScrollView {
            id: scroll
            anchors.fill: parent
            contentWidth: availableWidth
            PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff

            ColumnLayout {
                id: content
                width: scroll.availableWidth
                spacing: Kirigami.Units.largeSpacing

                PlasmaExtras.PlaceholderMessage {
                    visible: root.errorText !== ""
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    iconName: "dialog-warning"
                    text: i18n("Não foi possível ler os dados do sistema")
                    explanation: root.errorText
                }

                ColumnLayout {
                    visible: root.errorText === "" && root.payload !== null
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.largeSpacing

                    Kirigami.Heading { level: 4; text: i18n("Processador") }
                    UsageRow {
                        title: i18n("Uso da CPU")
                        detail: root.payload ? root.fmtPercent(root.payload.cpu.percent) : ""
                        value: root.payload ? root.payload.cpu.percent / 100 : 0
                    }
                    ValueRow {
                        title: i18n("Carga média (1 / 5 / 15 min)")
                        value: root.payload
                            ? root.payload.cpu.load.map(v => Number(v).toLocaleString(root.locale, "f", 2)).join(" / ")
                            : ""
                    }

                    Kirigami.Separator { Layout.fillWidth: true }
                    Kirigami.Heading { level: 4; text: i18n("Memória") }
                    UsageRow {
                        title: i18n("RAM")
                        detail: root.payload
                            ? i18n("%1 de %2", root.fmtBytes(root.payload.memory.used), root.fmtBytes(root.payload.memory.total))
                            : ""
                        value: root.payload ? root.ratio(root.payload.memory.used, root.payload.memory.total) : 0
                    }
                    UsageRow {
                        visible: root.payload !== null && root.payload.memory.swapTotal > 0
                        title: i18n("Swap")
                        detail: root.payload
                            ? i18n("%1 de %2", root.fmtBytes(root.payload.memory.swapUsed), root.fmtBytes(root.payload.memory.swapTotal))
                            : ""
                        value: root.payload ? root.ratio(root.payload.memory.swapUsed, root.payload.memory.swapTotal) : 0
                    }

                    Kirigami.Separator { Layout.fillWidth: true }
                    Kirigami.Heading { level: 4; text: i18n("Disco") }
                    Repeater {
                        model: root.payload ? root.payload.disks : []
                        delegate: UsageRow {
                            required property var modelData
                            title: modelData.mount
                            detail: i18n("%1 de %2", root.fmtBytes(modelData.used), root.fmtBytes(modelData.total))
                            value: root.ratio(modelData.used, modelData.total)
                        }
                    }

                    Kirigami.Separator { Layout.fillWidth: true }
                    Kirigami.Heading { level: 4; text: i18n("Temperaturas e GPU") }
                    ValueRow {
                        title: i18n("Temperatura da CPU")
                        value: root.payload && root.payload.cpuTemp !== null ? root.fmtTemp(root.payload.cpuTemp) : i18n("indisponível")
                        valueColor: root.payload && root.payload.cpuTemp !== null
                            ? root.tempColor(root.payload.cpuTemp) : Kirigami.Theme.disabledTextColor
                    }
                    ValueRow {
                        readonly property var gpu: root.payload ? root.payload.gpu : null
                        visible: gpu !== null
                        title: gpu && gpu.name ? gpu.name : i18n("GPU NVIDIA")
                        value: !gpu ? ""
                            : !gpu.active ? i18n("Dormindo (economia de energia)")
                            : gpu.temp !== null ? root.fmtTemp(gpu.temp)
                            : i18n("Ativa")
                        valueColor: gpu && gpu.active && gpu.temp !== null
                            ? root.tempColor(gpu.temp) : Kirigami.Theme.disabledTextColor
                    }
                    UsageRow {
                        readonly property var gpu: root.payload ? root.payload.gpu : null
                        visible: gpu !== null && gpu.active && gpu.util !== null
                        title: i18n("Uso da GPU")
                        detail: visible ? i18n("%1 · VRAM %2 de %3", root.fmtPercent(gpu.util),
                                               root.fmtBytes(gpu.memUsed), root.fmtBytes(gpu.memTotal)) : ""
                        value: visible ? gpu.util / 100 : 0
                    }
                }
            }
        }
    }
}
