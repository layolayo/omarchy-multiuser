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
  property var otherUsers: []

  function sanitizeText(value) {
    return String(value ?? "").replace(/[<>&]/g, "").slice(0, 64)
  }

  function validUsername(value) {
    return /^[a-z_][a-z0-9_-]{0,31}$/.test(String(value ?? ""))
  }

  function close() {
    popupOpen = false
  }

  function refreshAccountInfo() {
    if (!infoProcess.running) {
      infoProcess.running = true
    }
  }

  function switchToUser(targetUser) {
    root.close()
    if (validUsername(targetUser)) {
      root.bar.run("printf '%s\\n' '" + targetUser + "' > /var/lib/omarchy-multiuser/next-user 2>/dev/null || true; uwsm stop")
    } else {
      root.bar.run("uwsm stop")
    }
  }

  onPopupOpenChanged: {
    if (popupOpen) {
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
      "users=$(getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ && $7 != \"\" { print $1 }' | paste -sd: -); " +
      "printf '%s %s\\n' \"$admin\" \"$users\""
    ]
    stdout: SplitParser {
      onRead: data => {
        const line = String(data).trim()
        const sep = line.indexOf(" ")
        if (sep < 0) return
        root.isAdmin = line.slice(0, sep) === "1"
        const rawUsers = line.slice(sep + 1).split(":")
        const filtered = []
        for (let i = 0; i < rawUsers.length && filtered.length < 12; i++) {
          const u = root.sanitizeText(rawUsers[i])
          if (u !== "" && u !== root.activeUser && root.validUsername(u)) {
            filtered.push(u)
          }
        }
        root.otherUsers = filtered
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
      spacing: Style.space(6)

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

      Rectangle {
        width: parent.width
        height: 1
        color: Commons.Color.popups.text
        opacity: 0.15
      }

      Text {
        visible: root.otherUsers.length > 0
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("switchTo.heading")
        color: Commons.Color.popups.mutedText ?? Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.caption ?? Style.font.body
        opacity: 0.75
      }

      Repeater {
        model: root.otherUsers

        Rectangle {
          required property string modelData
          width: column.width
          height: Style.space(34)
          radius: Style.space(6)
          color: userMouse.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.12) : "transparent"

          Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(8)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: "\u{F0009}  " + modelData
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          MouseArea {
            id: userMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.switchToUser(modelData)
          }
        }
      }

      Text {
        visible: root.otherUsers.length === 0
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("accounts.none")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        opacity: 0.65
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Commons.Color.popups.text
        opacity: 0.15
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
