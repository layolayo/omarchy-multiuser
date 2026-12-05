import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "layolayo.multiuser"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property string activeUser: sanitizeText(Quickshell.env("USER") ?? "")
  property bool isAdmin: false
  property int otherUserCount: 0
  property bool infoLoaded: false

  function sanitizeText(value) {
    return String(value ?? "").replace(/[<>&]/g, "").slice(0, 64)
  }

  function close() {
    popupOpen = false
  }

  function refreshAccountInfo() {
    if (!infoProcess.running) {
      infoProcess.running = true
    }
  }

  onPopupOpenChanged: {
    if (popupOpen && !infoLoaded) {
      refreshAccountInfo()
    }
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Process {
    id: infoProcess
    command: [
      "/bin/sh",
      "-c",
      "groups=$(id -nG 2>/dev/null || true); " +
      "case \" $groups \" in *\" wheel \"*) admin=1 ;; *) admin=0 ;; esac; " +
      "total=$(getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ && $7 != \"\" { c++ } END { print c+0 }'); " +
      "printf '%s %s\\n' \"$admin\" \"$total\""
    ]
    stdout: SplitParser {
      onRead: data => {
        const parts = String(data).trim().split(/\s+/)
        if (parts.length >= 2) {
          root.isAdmin = parts[0] === "1"
          const total = parseInt(parts[1], 10)
          root.otherUserCount = isNaN(total) ? 0 : Math.max(0, total - 1)
          root.infoLoaded = true
        }
      }
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.activeUser !== "" ? ("\u{F0004} " + root.activeUser) : "\u{F0004}"
    tooltipText: strings.t("tooltip").arg(root.activeUser)
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(240))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("title")
        color: Commons.Color.popups.mutedText ?? Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.caption ?? Style.font.body
        opacity: 0.75
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: root.activeUser
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: root.isAdmin ? strings.t("role.admin") : strings.t("role.standard")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        opacity: 0.85
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: root.otherUserCount > 0
          ? strings.tn("accounts.other", root.otherUserCount).arg(Commons.I18n.formatNumber(root.otherUserCount))
          : strings.t("accounts.none")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        opacity: 0.7
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Commons.Color.popups.text
        opacity: 0.15
      }

      Rectangle {
        id: switchRow
        width: parent.width
        height: Style.space(34)
        radius: Style.space(6)
        color: switchMouse.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.12) : "transparent"

        Text {
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.leftMargin: Style.space(8)
          textFormat: Text.PlainText
          text: "\u{F0009}  " + strings.t("action.switchUser")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        MouseArea {
          id: switchMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.close()
            root.bar.run("uwsm stop")
          }
        }
      }

      Rectangle {
        id: lockRow
        width: parent.width
        height: Style.space(34)
        radius: Style.space(6)
        color: lockMouse.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.12) : "transparent"

        Text {
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.leftMargin: Style.space(8)
          textFormat: Text.PlainText
          text: "\u{F033E}  " + strings.t("action.lockScreen")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        MouseArea {
          id: lockMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.close()
            root.bar.run("omarchy-lock-screen")
          }
        }
      }
    }
  }
}
