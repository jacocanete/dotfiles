//@ pragma UseQApplication
import QtQuick
import QtQuick.Particles
import QtMultimedia
import Quickshell
import Quickshell.Wayland

// Kids mode: a dark, empty screen that answers every key, click and mouse
// movement with something colorful and a sound. `kids-mode` starts it and
// switches the desktop's shortcuts off. Hold Ctrl + Shift + Q to leave.
ShellRoot {
  id: root

  readonly property int holdToLeave: 2000
  readonly property int mostPops: 45

  readonly property var letters: ({
    A: "🍎", B: "🐻", C: "🐱", D: "🐶", E: "🐘", F: "🐸", G: "🦒", H: "🐴", I: "🍦", J: "🪼", K: "🐨", L: "🦁", M: "🐵",
    N: "🥜", O: "🐙", P: "🐷", Q: "👸", R: "🌈", S: "⭐", T: "🐯", U: "🦄", V: "🎻", W: "🐳", X: "🎄", Y: "🪀", Z: "🦓"
  })
  readonly property var things: ["🦄", "🐶", "🐱", "🐰", "🐼", "🦋", "🐞", "🐢", "🐬", "🦖", "🦕", "🐥", "🐧", "🦊", "🐝",
    "🌈", "⭐", "🌸", "🌻", "🎈", "🎁", "🧁", "🍭", "🍓", "🍉", "🍩", "🎀", "👑", "🪁", "🚀", "🧸", "💖"]
  readonly property var riders: ["🚂", "🚗", "🚌", "🚜", "🐎", "🦖", "🐇", "🐢", "🐌", "🚒"]
  readonly property var bright: ["#ff5fa2", "#ff8a3d", "#ffd93d", "#6ee36e", "#3dd6ff", "#6f9bff", "#b57bff", "#ff6b6b"]
  readonly property var silly: ["boing", "pop", "bubble", "whistle-up", "whistle-down", "sparkle", "giggle", "quack", "meow", "chirp", "honk"]
  readonly property var animalSounds: ({ "🐱": "meow", "🐥": "quack", "🐧": "quack", "🚗": "honk", "🚌": "honk", "🚂": "honk", "🚒": "honk" })

  function pick(list) { return list[Math.floor(Math.random() * list.length)] }
  function between(a, b) { return a + Math.random() * (b - a) }

  property real lastSound: 0
  function play(name) {
    // Mashing the keyboard should sound busy, not like a wall of noise.
    const now = Date.now()
    if (now - lastSound < 70) return
    lastSound = now
    for (let i = 0; i < sounds.count; i++) {
      const sound = sounds.objectAt(i)
      if (sound.name === name && !sound.playing) { sound.play(); return }
    }
  }

  property var singing: null
  function sing(letter) {
    // One voice at a time, and never throttled, or quick typing would drop notes from the tune.
    if (singing) singing.stop()
    singing = voices.objectAt(letter.charCodeAt(0) - 65)
    singing.play()
  }

  Instantiator {
    id: voices
    model: 26
    delegate: SoundEffect {
      required property int index
      source: Qt.resolvedUrl("sounds/letter-" + String.fromCharCode(97 + index) + ".wav")
      volume: 0.8
    }
  }

  Instantiator {
    id: sounds
    // Two of each, so one can start while the last is still ringing.
    model: {
      const names = ["tada"].concat(root.silly)
      for (let i = 0; i < 10; i++) names.push("note" + i)
      return names.concat(names)
    }
    delegate: SoundEffect {
      required property string modelData
      readonly property string name: modelData
      source: Qt.resolvedUrl("sounds/" + name + ".wav")
      volume: 0.6
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: window
      required property var modelData
      screen: modelData
      color: "#0b0a1a"
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "kids-mode"

      IdleInhibitor { window: window; enabled: true }

      Item {
        id: stage
        anchors.fill: parent
        focus: true

        property int popped: 0
        readonly property real unit: Math.min(width, height)

        function pop(text, options) {
          if (popped >= root.mostPops) return
          const o = options || {}
          const size = o.size || root.between(unit * 0.16, unit * 0.3)
          popped++
          popComponent.createObject(pops, {
            text: text, size: size, tint: o.tint || root.pick(root.bright), move: o.move || root.pick(["bounce", "spin", "float", "wiggle"]),
            cx: o.x !== undefined ? o.x : root.between(size * 0.6, width - size * 0.6),
            cy: o.y !== undefined ? o.y : root.between(size * 0.6, height - size * 0.6)
          })
        }

        function burst(x, y, count) {
          for (const emitter of [confetti, glow]) {
            emitter.x = x; emitter.y = y
            emitter.burst(count)
          }
        }

        function ride(leftward) {
          if (popped >= root.mostPops) return
          const rider = root.pick(root.riders)
          popped++
          rideComponent.createObject(pops, { text: rider, leftward: leftward, size: root.between(unit * 0.2, unit * 0.32), cy: root.between(height * 0.2, height * 0.8) })
          root.play(root.animalSounds[rider] || "whistle-up")
        }

        function celebrate() {
          rainbow.restart()
          for (let i = 0; i < 5; i++) burst(root.between(0, width), root.between(0, height * 0.6), 22)
          root.play("tada")
        }

        // How many letters of the alphabet she has sung in order, starting from A.
        property int sung: 0
        function follow(letter) {
          const index = letter.charCodeAt(0) - 65
          sung = index === sung ? sung + 1 : index === 0 ? 1 : 0
          if (sung < 26) return
          sung = 0
          finale.restart()
        }
        // Lets the Z finish first.
        Timer { id: finale; interval: 1200; onTriggered: stage.celebrate() }

        function key(event) {
          const letter = event.text.toUpperCase()
          if (/^[A-Z]$/.test(letter)) {
            const size = unit * root.between(0.26, 0.36)
            const x = root.between(size, width - size * 1.4), y = root.between(size * 0.6, height - size * 0.6)
            pop(letter, { size: size, x: x, y: y, move: "wiggle" })
            pop(root.letters[letter], { size: size * 0.75, x: x + size * 0.8, y: y, move: "wiggle" })
            burst(x, y, 14)
            root.sing(letter)
            follow(letter)
          } else if (/^[1-9]$/.test(letter)) {
            // Count them out: 4 shows a big 4 and four of something.
            const n = Number(letter), thing = root.pick(root.things), size = unit * 0.15
            const y = root.between(height * 0.35, height * 0.8)
            pop(letter, { size: unit * 0.3, x: width / 2, y: y - unit * 0.22, move: "wiggle" })
            for (let i = 0; i < n; i++) pop(thing, { size: size, x: width / 2 + (i - (n - 1) / 2) * size * 1.15, y: y, move: "bounce" })
            root.play("note" + n)
          } else if (event.key === Qt.Key_Space) {
            celebrate()
          } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            ride(event.key === Qt.Key_Left)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            for (let i = 0; i < 6; i++) pop(root.pick(root.things))
            root.play("sparkle")
          } else {
            const size = unit * root.between(0.18, 0.3), thing = root.pick(root.things)
            const x = root.between(size, width - size), y = root.between(size, height - size)
            pop(thing, { size: size, x: x, y: y })
            burst(x, y, 14)
            root.play(root.animalSounds[thing] || root.pick(root.silly))
          }
        }

        Keys.onPressed: event => {
          event.accepted = true
          // Checked on repeats too, so Q may go down before Ctrl and Shift.
          if (event.key === Qt.Key_Q && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
            leave.start()
            return
          }
          if (event.isAutoRepeat) return
          key(event)
        }
        Keys.onReleased: event => {
          event.accepted = true
          // Little hands on other keys must not cancel the hold.
          if (!event.isAutoRepeat && [Qt.Key_Q, Qt.Key_Control, Qt.Key_Shift].includes(event.key)) leave.stop()
        }

        Timer { id: leave; interval: root.holdToLeave; onTriggered: Qt.quit() }

        // A rainbow that sweeps up and fades, for the space bar.
        Repeater {
          model: 7
          Rectangle {
            required property int index
            readonly property real r: stage.width * (0.5 - index * 0.032)
            width: r * 2; height: r * 2; radius: r
            x: stage.width / 2 - r; y: stage.height * 1.05 - r
            color: "transparent"
            border.width: stage.width * 0.033
            border.color: ["#ff6b6b", "#ff9f45", "#ffd93d", "#6ee36e", "#3dd6ff", "#6f7bff", "#c07bff"][index]
            opacity: rainbow.shown * 0.9
            scale: 0.6 + 0.4 * rainbow.grown
          }
        }
        SequentialAnimation {
          id: rainbow
          property real shown: 0
          property real grown: 0
          ParallelAnimation {
            NumberAnimation { target: rainbow; property: "shown"; to: 1; duration: 500 }
            NumberAnimation { target: rainbow; property: "grown"; from: 0; to: 1; duration: 900; easing.type: Easing.OutBack }
          }
          PauseAnimation { duration: 1400 }
          NumberAnimation { target: rainbow; property: "shown"; to: 0; duration: 900 }
        }

        Item { id: pops; anchors.fill: parent }

        ParticleSystem { id: system; anchors.fill: parent }
        ImageParticle {
          system: system; groups: ["ribbon"]
          source: "qrc:///particleresources/glowdot.png"
          color: Qt.hsla(mouse.hue, 1, 0.6, 1); colorVariation: 0.05
        }
        Emitter {
          system: system; group: "ribbon"
          x: mouse.mouseX - 4; y: mouse.mouseY - 4; width: 8; height: 8
          enabled: mouse.moving
          emitRate: 260; lifeSpan: 1100
          size: 120; sizeVariation: 20; endSize: 20
          velocity: AngleDirection { angleVariation: 360; magnitude: 10 }
        }
        // Every group gets exactly one ImageParticle: Qt crashes when two share a
        // group that a burst makes bigger.
        ImageParticle {
          system: system; groups: ["glow"]
          source: "qrc:///particleresources/glowdot.png"
          color: "#ffffff"; redVariation: 0.8; greenVariation: 0.8; blueVariation: 0.8
        }
        ImageParticle {
          system: system; groups: ["trail"]
          source: "qrc:///particleresources/star.png"
          color: Qt.hsla(mouse.hue, 0.95, 0.65, 1); colorVariation: 0.15
          rotationVariation: 180; rotationVelocityVariation: 120
        }
        ImageParticle {
          system: system; groups: ["confetti"]
          source: "qrc:///particleresources/star.png"
          color: "#ffffff"; redVariation: 0.6; greenVariation: 0.6; blueVariation: 0.6
          rotationVariation: 180; rotationVelocityVariation: 200
        }
        Emitter {
          system: system; group: "trail"
          x: mouse.mouseX - 6; y: mouse.mouseY - 6; width: 12; height: 12
          enabled: mouse.moving
          emitRate: 130; lifeSpan: 1300; lifeSpanVariation: 400
          size: 90; sizeVariation: 40; endSize: 10
          velocity: AngleDirection { angleVariation: 360; magnitude: 45; magnitudeVariation: 45 }
          acceleration: PointDirection { y: 60 }
        }
        Emitter {
          id: confetti
          system: system; group: "confetti"
          enabled: false
          lifeSpan: 1500; lifeSpanVariation: 500
          size: 64; sizeVariation: 34; endSize: 10
          velocity: AngleDirection { angleVariation: 360; magnitude: 320; magnitudeVariation: 200 }
          acceleration: PointDirection { y: 330 }
        }

        Emitter {
          id: glow
          system: system; group: "glow"
          enabled: false
          lifeSpan: 1500; lifeSpanVariation: 500
          size: 64; sizeVariation: 34; endSize: 10
          velocity: AngleDirection { angleVariation: 360; magnitude: 320; magnitudeVariation: 200 }
          acceleration: PointDirection { y: 330 }
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.AllButtons
          cursorShape: Qt.BlankCursor

          property real hue: 0
          property bool moving: false
          property real wheeled: 0

          onPositionChanged: { hue = (hue + 0.006) % 1; moving = true; still.restart() }
          onPressed: event => {
            const thing = root.pick(root.things)
            stage.pop(thing, { x: event.x, y: event.y, size: stage.unit * 0.2 })
            stage.burst(event.x, event.y, 26)
            root.play(root.animalSounds[thing] || root.pick(["pop", "boing", "sparkle", "giggle", "bubble"]))
          }
          onWheel: event => {
            const now = Date.now()
            if (now - wheeled < 90) return
            wheeled = now
            stage.pop(root.pick(["🫧", "🎈", "🦋"]), { x: event.x + root.between(-150, 150), y: event.y, size: stage.unit * root.between(0.08, 0.16), move: "float" })
            root.play("bubble")
          }
          Timer { id: still; interval: 120; onTriggered: mouse.moving = false }
        }

        // Her pointer: a fairy that leans the way the mouse is going.
        Text {
          visible: mouse.containsMouse
          x: mouse.mouseX - width / 2; y: mouse.mouseY - height / 2
          text: "🧚"; font.pixelSize: 76
          rotation: mouse.moving ? 14 : 0
          Behavior on rotation { NumberAnimation { duration: 160 } }
        }

        // For the grown-up, for a few seconds.
        Text {
          id: hint
          anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
          text: leave.running ? "Keep holding…" : "Grown-ups: hold Ctrl + Shift + Q for 2 seconds to leave\nStuck? Press Super + Ctrl + Alt + Shift + Q"
          color: "#8d8ab0"; font.pixelSize: 20
          horizontalAlignment: Text.AlignHCenter
          opacity: leave.running || hintTime.running ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: 600 } }
          Timer { id: hintTime; interval: 6000; running: true }
        }

        Component {
          id: popComponent
          Text {
            id: item
            property real size
            property real cx
            property real cy
            property color tint
            property string move
            property real lift: 0

            font.pixelSize: size; font.bold: true; font.family: "Noto Sans"
            color: tint; style: Text.Outline; styleColor: "white"
            x: cx - width / 2; y: cy - height / 2 + lift
            scale: 0
            Component.onDestruction: stage.popped--

            SequentialAnimation {
              running: true
              NumberAnimation { target: item; property: "scale"; to: 1; duration: 550; easing.type: Easing.OutBack; easing.overshoot: 2.6 }
              PauseAnimation { duration: 1500 }
              NumberAnimation { target: item; property: "opacity"; to: 0; duration: 700 }
              ScriptAction { script: item.destroy() }
            }
            NumberAnimation on rotation { running: item.move === "spin"; from: -180; to: 0; duration: 900; easing.type: Easing.OutBack }
            NumberAnimation on lift { running: item.move === "float"; from: 0; to: -stage.height * 0.35; duration: 2750; easing.type: Easing.InOutSine }
            SequentialAnimation on lift {
              running: item.move === "bounce"; loops: 3
              NumberAnimation { to: -item.size * 0.45; duration: 280; easing.type: Easing.OutQuad }
              NumberAnimation { to: 0; duration: 380; easing.type: Easing.OutBounce }
            }
            SequentialAnimation on rotation {
              running: item.move === "wiggle"; loops: 5
              NumberAnimation { to: 11; duration: 130 }
              NumberAnimation { to: -11; duration: 260 }
              NumberAnimation { to: 0; duration: 130 }
            }
          }
        }

        Component {
          id: rideComponent
          Text {
            id: rider
            property bool leftward
            property real size
            property real cy
            property real hop: 0

            font.pixelSize: size
            y: cy - height / 2 + hop
            // These emoji all face left, so mirror them to go right.
            transform: Scale { origin.x: rider.width / 2; xScale: rider.leftward ? 1 : -1 }
            Component.onDestruction: stage.popped--

            SequentialAnimation {
              running: true
              NumberAnimation {
                target: rider; property: "x"; duration: 3200
                from: rider.leftward ? stage.width : -rider.size * 1.4
                to: rider.leftward ? -rider.size * 1.4 : stage.width
              }
              ScriptAction { script: rider.destroy() }
            }
            SequentialAnimation on hop {
              running: true; loops: Animation.Infinite
              NumberAnimation { to: -rider.size * 0.18; duration: 200; easing.type: Easing.OutQuad }
              NumberAnimation { to: 0; duration: 200; easing.type: Easing.InQuad }
            }
          }
        }
      }
    }
  }
}
