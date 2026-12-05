import QtQuick
import Quickshell
import Quickshell.Wayland
import "omarchysplash" as OmarchySplash

// Multi-user adaptation of Omarchy's Splash.qml.
// Preserves the exact visual hierarchy while adding a keyboard/mouse user
// picker between the logo and the password field.
PanelWindow {
  id: window

  required property var shell
  readonly property var colors: shell.colors
  readonly property OmarchySplash.Password password: shell.password
  readonly property OmarchySplash.Layouts layouts: shell.layouts
  readonly property bool multiUser: shell.users.length > 1

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "omarchy-splash"
  color: colors.background

  FontLoader {
    id: mono
    source: "file:///usr/share/fonts/noto/NotoSansMono-Regular.ttf"
  }

  MouseArea {
    id: pointer

    property point last: Qt.point(NaN, NaN)
    property bool moved: false

    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    hoverEnabled: true
    cursorShape: field.visible && moved ? Qt.ArrowCursor : Qt.BlankCursor
    onPositionChanged: mouse => {
      if (field.visible && !isNaN(last.x) && (mouse.x !== last.x || mouse.y !== last.y)) moved = true
      last = Qt.point(mouse.x, mouse.y)
    }
    onMovedChanged: if (moved) window.shell.showPointer()
  }

  function reveal(shown, held) {
    password.revealHeld = !!held && shown && field.visible
    password.revealed = shown && field.visible
  }

  OmarchySplash.Logo {
    id: logo
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round((parent.height - height) / 2) - 24
    width: Math.min(810, parent.width - 80)
    height: width * 19 / 81
    color: window.colors.accent
  }

  // User picker row centred between the logo and password field.
  Item {
    id: userPicker
    visible: field.visible
    width: 286
    height: 36
    x: (parent.width - width) / 2
    y: logo.y + logo.height + 28

    Text {
      id: prevArrow
      visible: window.multiUser
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: "‹"
      font.family: mono.name
      font.pixelSize: 22
      color: prevHover.containsMouse ? window.colors.accent : window.colors.foreground

      MouseArea {
        id: prevHover
        anchors.fill: parent
        anchors.margins: -10
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: window.shell.prevUser()
      }
    }

    Text {
      id: userName
      anchors.centerIn: parent
      width: parent.width - 56
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: window.shell.user
      textFormat: Text.PlainText
      font.family: mono.name
      font.pixelSize: 18
      color: window.colors.foreground
    }

    Text {
      id: nextArrow
      visible: window.multiUser
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: "›"
      font.family: mono.name
      font.pixelSize: 22
      color: nextHover.containsMouse ? window.colors.accent : window.colors.foreground

      MouseArea {
        id: nextHover
        anchors.fill: parent
        anchors.margins: -10
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: window.shell.nextUser()
      }
    }
  }

  Item {
    id: field
    visible: window.shell.phase === "password"
    onVisibleChanged: if (!visible) {
      pointer.moved = false
      window.reveal(false)
    }
    width: 286
    height: 48
    x: (parent.width - width) / 2
    y: userPicker.y + userPicker.height + 16

    readonly property color color: window.password.failed ? window.colors.error : window.colors.foreground
    readonly property real contentEnd: width - eye.anchors.rightMargin - eye.width - 8

    OmarchySplash.Lock {
      anchors.right: parent.left
      anchors.rightMargin: 15
      anchors.verticalCenter: parent.verticalCenter
      height: parent.height * 0.8
      color: field.color
      cutout: window.colors.background
    }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.05)
      border.width: 2
      border.color: field.color
    }

    OmarchySplash.Eye {
      id: eye
      anchors.right: parent.right
      anchors.rightMargin: 16
      anchors.verticalCenter: parent.verticalCenter
      height: 14
      color: field.color
      cutout: Qt.tint(window.colors.background, Qt.rgba(0, 0, 0, 0.05))
      crossed: !window.password.revealed

      MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        onClicked: window.reveal(!window.password.revealed)
      }
    }

    Item {
      x: 18
      width: field.contentEnd - x
      height: parent.height
      clip: true
      visible: window.password.revealed

      Text {
        id: shown
        x: Math.min(0, parent.width - width)
        anchors.verticalCenter: parent.verticalCenter
        text: window.password.text
        textFormat: Text.PlainText
        font.family: mono.name
        font.pixelSize: 20
        color: window.colors.foreground
      }
    }

    Repeater {
      model: window.password.revealed ? 0 : Math.max(0, Math.min(Math.floor((field.contentEnd - 27) / 12) + 1, [...window.password.text].length))

      Rectangle {
        required property int index
        x: 20 + index * 12
        y: (field.height - height) / 2
        width: 7
        height: 7
        radius: 3.5
        color: window.colors.foreground
      }
    }
  }

  Item {
    id: layoutIndicator
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.margins: 32
    width: toggle.width
    height: toggle.height
    visible: field.visible && window.layouts.count > 1

    property color tint: window.colors.foreground

    ColorAnimation {
      id: layoutFlash
      target: layoutIndicator
      property: "tint"
      from: window.colors.accent
      to: window.colors.foreground
      duration: 450
      easing.type: Easing.OutQuad
    }

    Connections {
      target: window.layouts
      function onIndexChanged() {
        if (field.visible) layoutFlash.restart()
      }
    }

    Row {
      id: toggle
      spacing: 10

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: window.layouts.label
        textFormat: Text.PlainText
        font.family: mono.name
        font.pixelSize: 16
        color: layoutIndicator.tint
      }

      OmarchySplash.Keyboard {
        anchors.verticalCenter: parent.verticalCenter
        height: 14
        color: layoutIndicator.tint
      }
    }

    MouseArea {
      anchors.fill: parent
      anchors.margins: -8
      onClicked: {
        window.layouts.next()
        window.password.touchReveal()
      }
    }
  }

  Rectangle {
    visible: window.shell.phase === "progress"
    width: 300
    height: 10
    x: (parent.width - width) / 2
    y: field.y + (field.height - height) / 2
    color: Qt.tint(window.colors.background, Qt.alpha(window.colors.foreground, 0.1))

    Rectangle {
      width: Math.max(1, Math.round(parent.width * window.shell.progress))
      height: parent.height
      color: window.colors.foreground
    }
  }

  Text {
    x: (parent.width - width) / 2
    y: field.y + field.height + 24
    width: Math.min(implicitWidth, parent.width - 80)
    horizontalAlignment: Text.AlignHCenter
    text: window.shell.message ?? ""
    textFormat: Text.PlainText
    elide: Text.ElideRight
    font.family: mono.name
    font.pixelSize: 14
    color: window.colors.foreground
    opacity: 0.75
  }

  TextInput {
    width: 1
    height: 1
    opacity: 0
    focus: true
    echoMode: TextInput.Password

    onTextChanged: {
      if (text === "") return
      window.password.append(text)
      text = ""
    }

    Keys.onReleased: event => {
      if (event.key === Qt.Key_F8 && !event.isAutoRepeat && window.password.revealHeld) {
        window.reveal(false)
      }
    }
    Keys.onPressed: event => {
      event.accepted = true

      if (field.visible && window.multiUser) {
        if (event.key === Qt.Key_Up || (event.key === Qt.Key_Left && window.password.text === "")) {
          window.shell.prevUser()
          return
        }
        if (event.key === Qt.Key_Down || (event.key === Qt.Key_Right && window.password.text === "")) {
          window.shell.nextUser()
          return
        }
      }

      const action = window.password.actionForKey(
        event.key, event.modifiers, event.text, event.isAutoRepeat,
        field.visible, window.layouts.count
      )
      if (action === "toggleReveal") {
        window.reveal(!window.password.revealed)
      } else if (action === "nextLayout") {
        window.layouts.next()
        window.password.touchReveal()
      } else if (action === "reveal") {
        window.reveal(true, true)
      } else if (action === "dismiss") {
        window.shell.dismiss()
      } else if (action === "submit") {
        window.shell.submit()
      } else if (action === "removeLast") {
        window.password.removeLast()
      } else if (action === "clear") {
        window.password.clear()
      } else if (action === "append") {
        window.password.append(event.text)
      }
    }
  }
}
