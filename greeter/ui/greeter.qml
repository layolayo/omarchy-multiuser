import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import "omarchysplash" as OmarchySplash

// Multi-user login screen for Omarchy.
// Reuses Omarchy's splash components (Logo, Lock, Eye, Keyboard, Password,
// Layouts, SplashColors) and adds a user selector before calling
// Greetd.createSession(selectedUser).
ShellRoot {
  id: root

  readonly property bool previewMode: (Quickshell.env("OMARCHY_GREETER_PREVIEW") ?? "") === "1"

  readonly property var users: {
    const raw = Quickshell.env("OMARCHY_GREETER_USERS") ?? ""
    const parsed = raw.split(":").filter(u => u.length > 0)
    if (parsed.length > 0) return parsed
    const fallback = Quickshell.env("OMARCHY_GREETER_USER") ?? ""
    return fallback.length > 0 ? [fallback] : ["user"]
  }

  property int userIndex: {
    const initial = Quickshell.env("OMARCHY_GREETER_USER") ?? ""
    const idx = users.indexOf(initial)
    return idx >= 0 ? idx : 0
  }

  readonly property string user: users[userIndex] ?? ""
  readonly property var session: ["/usr/share/omarchy/default/splash/login-session"]

  property string phase: "password"
  property string message: previewMode ? "Preview mode — Up/Down switches user, Esc exits" : ""
  readonly property OmarchySplash.Password password: OmarchySplash.Password {
    editable: root.phase === "password"
  }
  property real progress: 0
  property string pending: ""

  readonly property OmarchySplash.Layouts layouts: OmarchySplash.Layouts {
    layout: Quickshell.env("OMARCHY_SPLASH_XKBLAYOUT") ?? ""
    variant: Quickshell.env("OMARCHY_SPLASH_XKBVARIANT") ?? ""
    onIndexChanged: {
      if (root.previewMode) return
      switchLayout.command = ["hyprctl", "switchxkblayout", "all", String(index)]
      switchLayout.running = true
    }
  }

  Process {
    id: switchLayout
  }

  readonly property var colors: theme.colors

  function selectUser(index) {
    if (phase !== "password" || users.length <= 1) return
    const nextIdx = ((index % users.length) + users.length) % users.length
    if (nextIdx === userIndex) return
    userIndex = nextIdx
    password.clear()
    password.failed = false
    if (previewMode) {
      message = "Selected user: " + user + " (Esc exits preview)"
    }
  }

  function nextUser() {
    selectUser(userIndex + 1)
  }

  function prevUser() {
    selectUser(userIndex - 1)
  }

  function dismiss() {
    if (previewMode) {
      Qt.quit()
      return
    }
    password.clear()
  }

  function submit() {
    if (phase !== "password" || user === "") return
    pending = password.take()
    if (previewMode) {
      message = "Preview: would authenticate '" + user + "' via greetd (Esc exits)"
      phase = "progress"
      fakeProgress.restart()
      previewReset.restart()
      return
    }
    phase = "progress"
    fakeProgress.restart()
    Greetd.createSession(user)
  }

  Timer {
    id: previewReset
    interval: 1200
    onTriggered: {
      fakeProgress.stop()
      root.progress = 0
      root.phase = "password"
      root.pending = ""
    }
  }

  function showPointer() {
    if (previewMode) return
    pointerOn.running = true
  }

  Process {
    id: pointerOn
    command: ["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"]
  }

  Process {
    id: saveLastUser
    onExited: Greetd.launch(root.session, [], true)
  }

  function refuse() {
    pending = ""
    password.failed = true
    phase = "password"
    fakeProgress.stop()
    progress = 0
  }

  Connections {
    target: Greetd
    enabled: !root.previewMode

    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) return
      if (root.pending === "") {
        Greetd.cancelSession()
        root.refuse()
        return
      }
      Greetd.respond(root.pending)
      root.pending = ""
    }

    function onReadyToLaunch() {
      const lastUserFile = Quickshell.env("OMARCHY_MULTIUSER_LAST_USER_FILE") || "/var/lib/omarchy-multiuser/last-user"
      saveLastUser.command = ["/bin/sh", "-c", "printf '%s\\n' \"$1\" > \"$2\" 2>/dev/null || true", "sh", root.user, lastUserFile]
      saveLastUser.running = true
    }

    function onAuthFailure(message) {
      root.refuse()
    }

    function onError(error) {
      console.warn("greetd:", error)
      root.refuse()
    }
  }

  OmarchySplash.SplashColors {
    id: theme
    path: "/var/lib/omarchy/login/colors"
  }

  NumberAnimation {
    id: fakeProgress
    target: root
    property: "progress"
    from: 0
    to: 0.7
    duration: 15000
    easing.type: Easing.OutQuad
  }

  Variants {
    model: Quickshell.screens

    MultiUserSplash {
      required property var modelData
      screen: modelData
      shell: root
    }
  }
}
