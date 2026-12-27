// One KDE job (copying, moving, downloading …): progress, size, speed, time left, pause and cancel.
// All values come live from the job. Used by the popups and the dashboard's Notifications tab.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager

Rectangle {
    id: card

    required property var dash          // dashboard root: colors
    required property var jobs          // NotificationManager.Notifications with the jobs
    required property int row
    required property var job           // NotificationManager.Job (jobDetails role)
    required property int jobState
    required property int jobError
    required property int percentage
    required property bool suspendable
    required property bool killable
    property string title
    property string appName
    property var iconSource
    property bool closable: true        // popups: × hides the card, the job keeps running
    readonly property bool hovered: hover.hovered
    signal closeClicked()

    readonly property bool stopped: jobState === NotificationManager.Notifications.JobStateStopped
    readonly property bool paused: jobState === NotificationManager.Notifications.JobStateSuspended
    readonly property bool canceled: stopped && jobError === 1      // KJob::KilledJobError: the user canceled
    readonly property bool failed: stopped && jobError > 1
    readonly property string destUrl: job ? (job.effectiveDestUrl || job.destUrl || "").toString() : ""

    function ix() { return jobs.index(row, 0); }
    function size(b) {
        const u = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (b >= 1024 && i < 4) { b /= 1024; i++; }
        return (i ? b.toFixed(1) : Math.round(b)) + " " + u[i];
    }
    function dur(s) {
        s = Math.round(s);
        if (s < 60) return s + " s";
        if (s < 3600) return Math.floor(s / 60) + " min " + (s % 60) + " s";
        return Math.floor(s / 3600) + " h " + Math.floor(s % 3600 / 60) + " min";
    }
    readonly property string details: {
        if (failed) return (job && job.text) || "Failed";
        if (stopped) return canceled ? "Canceled" : "Done";
        if (!job) return "";
        const p = [];
        if (job.totalBytes > 0) p.push(size(job.processedBytes) + " of " + size(job.totalBytes));
        if (paused) p.push("Paused");
        else if (job.speed > 0) {
            p.push(size(job.speed) + "/s");
            if (job.totalBytes > job.processedBytes) p.push(dur((job.totalBytes - job.processedBytes) / job.speed) + " left");
        }
        return p.join("  ·  ");
    }

    width: parent ? parent.width : 360
    implicitHeight: content.implicitHeight + 24
    height: implicitHeight
    radius: 18
    color: hover.hovered ? dash.cCard2 : dash.cCard
    border.width: failed ? 2 : 0
    border.color: "#e5484d"
    Behavior on color { ColorAnimation { duration: 140 } }
    HoverHandler { id: hover }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 6

        RowLayout {
            spacing: 8
            Layout.fillWidth: true
            Kirigami.Icon {
                source: card.failed ? "dialog-error" : (card.iconSource || "folder-download")
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
            }
            Text {
                text: card.appName
                color: card.dash.cDim
                font.pixelSize: 11
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Rectangle {      // hide the card; the job keeps running
                visible: card.closable
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: 10
                color: closeHover.hovered ? "#e5484d" : "transparent"
                opacity: card.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Kirigami.Icon { anchors.centerIn: parent; width: 12; height: 12; source: "window-close-symbolic"; isMask: true; color: card.dash.cText }
                HoverHandler { id: closeHover }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.closeClicked() }
            }
        }
        Text {
            text: card.title
            color: card.dash.cText
            font.pixelSize: 14
            font.bold: true
            elide: Text.ElideMiddle
            Layout.fillWidth: true
        }
        Text {           // KDE's text: "2 of 4 files to Downloads" (on errors it's the message, shown below)
            visible: text !== "" && !card.failed
            text: card.job ? card.job.text : ""
            textFormat: Text.StyledText
            linkColor: card.dash.accent
            onLinkActivated: link => Qt.openUrlExternally(link)
            color: card.dash.cText
            opacity: 0.85
            font.pixelSize: 12
            elide: Text.ElideMiddle
            Layout.fillWidth: true
        }
        RowLayout {      // progress bar and percent
            visible: !card.stopped
            spacing: 10
            Layout.fillWidth: true
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                radius: 3
                color: Qt.alpha(card.dash.cText, 0.12)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(100, card.percentage)) / 100
                    height: parent.height
                    radius: 3
                    color: card.paused ? card.dash.cDim : card.dash.accent
                    Behavior on width { NumberAnimation { duration: 300 } }
                }
            }
            Text { text: card.percentage + " %"; color: card.dash.cText; font.pixelSize: 12; font.bold: true }
        }
        Text {
            visible: text !== ""
            text: card.details
            color: card.failed ? "#ff8a8d" : card.dash.cDim
            font.pixelSize: 12
            font.bold: card.stopped
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        Row {
            visible: (!card.stopped && (card.suspendable || card.killable)) || (card.stopped && card.jobError === 0 && card.destUrl !== "")
            spacing: 6
            Layout.topMargin: 2
            Pill { id: pauseBtn; visible: card.suspendable && !card.stopped; text: card.paused ? "Resume" : "Pause"
                   onClicked: card.paused ? card.jobs.resumeJob(card.ix()) : card.jobs.suspendJob(card.ix()) }
            Pill { id: cancelBtn; visible: card.killable && !card.stopped; text: "Cancel"; onClicked: card.jobs.killJob(card.ix()) }
            Pill { id: openBtn; visible: card.stopped && card.jobError === 0 && card.destUrl !== ""; text: "Open folder"
                   onClicked: { Qt.openUrlExternally(card.destUrl); card.closeClicked(); } }
        }
    }

    component Pill: Rectangle {
        property alias text: lbl.text
        signal clicked()
        width: lbl.implicitWidth + 22
        height: 26
        radius: 13
        color: pHover.hovered ? card.dash.accent : Qt.alpha(card.dash.accent, 0.35)
        Text { id: lbl; anchors.centerIn: parent; color: "white"; font.pixelSize: 12 }
        HoverHandler { id: pHover }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
}
