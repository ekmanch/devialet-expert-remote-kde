// The panel icon's glyph (docs/DESIGN.md §8; tray icon mockup v8,
// "Geometry" :232-260 and the dial()/level()/dashed()/slash() builders
// :285-332; Needle, Knob and Speaker: the "Panel icon" page's "Geometry
// (Needle, Knob, Speaker)" frame). Five styles on a 24-unit grid, five
// states, every stroke and fill in the one `color` it is handed:
// Kirigami.Theme.textColor on the panel, the menu's ink in the settings.
//
//   style       "dial"  - 270 deg arc (r 8.5, stroke 2.2, round caps, gap at
//                         the bottom) as a 28 % track, the same arc at
//                         100 % from 135 deg clockwise for `fraction`, hub
//                         r 1.7.
//               "level" - full ring (r 8.5, stroke 1.8) around a disc
//                         (r 6.6) cut by a horizontal chord at
//                         2 * r * fraction from the bottom. No hub.
//               "needle" - the Dial's arc over a 32 % track, and a needle
//                         (to r 5.2, stroke 2, round cap) on the hub,
//                         pointing at the end of the level.
//               "knob"  - the same arc at r 9.25, stroke 1.7, around a
//                         filled disc (r 6.6) with a notch, 2 wide, cut in
//                         from its edge to 1.2 from the center, pointing at
//                         the end of the level.
//               "speaker" - a filled speaker and three waves (stroke 1.7),
//                         32 % while not lit: one lights above the floor,
//                         two from a third of the range, three from two
//                         thirds. All of it at 92 %.
//   glyphState  "normal"  - the level at 100 %.
//               "muted"   - a slash across. Dial and Level: level (and hub)
//                           at 28 %. The others: the whole glyph at 44 %.
//               "off"     - the empty outline at 35 %; needle and notch at
//                           the floor, all three waves like the speaker.
//               "booting" - the empty outline pulsing 0.9 <-> 0.25 over
//                           1.1 s; steady 0.6 when `animate` is false.
//               "none"    - a dashed ring, the same for every style.
//
// The knob's notch is part of the disc's outline, so it is a hole: the panel
// shows through it in every state, with no mask of its own.
//
// The mute slash's halo is a cut-out, not a panel-coloured stroke: the
// panel's real colour cannot be known here (docs/DESIGN.md §8). The halo
// stroke is the inverted mask of a MultiEffect over `body`, built by the
// §6 effect rules: inside a Loader, layers on from creation, mask
// threshold 0.5 / spread 1.0.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Root is a plain Item: a Shape sizes itself from its
// path's bounds, the Item keeps the square slot.
Item {
    id: glyph

    property string style: "dial"
    property string glyphState: "normal"
    // 0..1 between the volume floor and ceiling. Only read in "normal"
    // and "muted".
    property real fraction: 0
    property color color: "black"
    property real size: 20
    // False for reduced motion: the host binds it to the desktop's
    // animation setting (this file stays free of Kirigami).
    property bool animate: true

    readonly property real u: glyph.size / 24
    readonly property bool isDial: glyph.style === "dial"
    readonly property bool isLevel: glyph.style === "level"
    readonly property bool isNeedle: glyph.style === "needle"
    readonly property bool isKnob: glyph.style === "knob"
    readonly property bool isSpeaker: glyph.style === "speaker"
    readonly property bool hasArc: glyph.isDial || glyph.isNeedle || glyph.isKnob
    readonly property bool volumeShown: glyph.glyphState === "normal" || glyph.glyphState === "muted"
    readonly property bool muted: glyph.glyphState === "muted"
    readonly property bool outlineOnly: glyph.glyphState === "off" || glyph.glyphState === "booting"
    readonly property bool noAmp: glyph.glyphState === "none"
    readonly property real clampedFraction: Math.min(1, Math.max(0, glyph.fraction))

    // Mockup opacities.
    readonly property real trackOpacity: glyph.isDial ? 0.28 : 0.32
    readonly property real mutedOpacity: 0.28
    // Needle, Knob and Speaker fade as one picture instead, so their unlit
    // parts stay fainter than the lit ones.
    readonly property bool fadesWhole: glyph.isNeedle || glyph.isKnob || glyph.isSpeaker
    readonly property real mutedWholeOpacity: glyph.fadesWhole ? 0.44 : 1.0
    readonly property real offOpacity: 0.35
    readonly property real dashedOpacity: 0.75
    readonly property real reducedMotionOpacity: 0.6
    readonly property real levelOpacity: glyph.muted && !glyph.fadesWhole ? glyph.mutedOpacity : 1.0

    // Shared geometry, in grid units.
    readonly property real ringRadius: 8.5
    readonly property real dialStroke: 2.2
    readonly property real arcRadius: glyph.isKnob ? 9.25 : glyph.ringRadius
    readonly property real arcStroke: glyph.isKnob ? 1.7 : glyph.dialStroke
    readonly property real ringStroke: 1.8
    readonly property real hubRadius: 1.7
    readonly property real fillRadius: 6.6
    readonly property real slashFrom: 5.2
    readonly property real slashTo: 18.8

    // Where the needle and the notch point: the end of the level, or the
    // floor while there is none. 0 is to the right, clockwise.
    readonly property real pointerAngle: 135 + (glyph.volumeShown ? 270 * glyph.clampedFraction : 0)
    readonly property real pointerCos: Math.cos(glyph.pointerAngle * Math.PI / 180)
    readonly property real pointerSin: Math.sin(glyph.pointerAngle * Math.PI / 180)
    // A point `along` the pointer from the center and `across` it. The
    // points are turned, not the item: CurveRenderer does not smooth edges
    // that are straight across or down in the path itself, and turning the
    // item made stairs of them.
    function pointerX(along, across) { return (12 + along * glyph.pointerCos - across * glyph.pointerSin) * glyph.u; }
    function pointerY(along, across) { return (12 + along * glyph.pointerSin + across * glyph.pointerCos) * glyph.u; }
    readonly property real needleLength: 5.2
    readonly property real notchDepth: 1.2
    // Where the needle's sides (1 from its axis) meet the hub, and the
    // notch's sides the disc's edge.
    readonly property real needleRoot: Math.sqrt(glyph.hubRadius * glyph.hubRadius - 1)
    readonly property real notchMouth: Math.sqrt(glyph.fillRadius * glyph.fillRadius - 1)

    // The speaker is drawn at 92 % around the center: at the design's size it
    // is 8 % wider than the Dial and looked too large beside the other panel
    // icons (docs/DESIGN.md §8).
    readonly property real speakerU: 0.92 * glyph.u
    readonly property int litWaves: !glyph.volumeShown || glyph.clampedFraction <= 0.001 ? 0
        : glyph.clampedFraction < 1 / 3 ? 1 : glyph.clampedFraction < 2 / 3 ? 2 : 3
    function waveColor(wave) {
        return glyph.tint(glyph.outlineOnly || wave <= glyph.litWaves ? 1.0 : glyph.trackOpacity);
    }

    // Level fill: the chord's height and half-width (mockup fillPath()).
    readonly property real chordY: 12 + glyph.fillRadius - 2 * glyph.fillRadius * glyph.clampedFraction
    readonly property real chordHalf: Math.sqrt(Math.max(0, glyph.fillRadius * glyph.fillRadius
                                                         - (glyph.chordY - 12) * (glyph.chordY - 12)))

    function tint(opacity) {
        return Qt.rgba(glyph.color.r, glyph.color.g, glyph.color.b, glyph.color.a * opacity);
    }

    implicitWidth: glyph.size
    implicitHeight: glyph.size

    // The booting pulse, CSS `pulse 1.1s ease-in-out infinite` between
    // 0.9 and 0.25. Runs only while booting, so an idle panel animates
    // nothing.
    property real pulse: 0.9
    SequentialAnimation {
        running: glyph.glyphState === "booting" && glyph.animate
        loops: Animation.Infinite
        NumberAnimation {
            target: glyph; property: "pulse"; from: 0.9; to: 0.25; duration: 550
            easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 0, 0.58, 1, 1, 1]
        }
        NumberAnimation {
            target: glyph; property: "pulse"; from: 0.25; to: 0.9; duration: 550
            easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 0, 0.58, 1, 1, 1]
        }
    }

    // Everything except the slash. Hidden while muted, when the Loader
    // below paints it through the halo cut-out instead.
    Item {
        id: body
        objectName: "body"
        anchors.fill: parent
        visible: !glyph.muted
        opacity: glyph.glyphState === "off" ? glyph.offOpacity
            : glyph.glyphState === "booting" ? (glyph.animate ? glyph.pulse : glyph.reducedMotionOpacity)
            : 1.0

        // ---- no amp: dashed ring. SVG `pathLength="48"
        // stroke-dasharray="3 3"` is eight 22.5 deg dashes; drawn as eight
        // arcs so it does not depend on a renderer's dash support. ----
        Shape {
            objectName: "dashedRing"
            anchors.fill: parent
            visible: glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: glyph.tint(glyph.dashedOpacity)
                strokeWidth: glyph.ringStroke * glyph.u
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 0; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 45; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 90; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 135; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 180; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 225; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 270; sweepAngle: 22.5 }
                PathAngleArc { centerX: 12 * glyph.u; centerY: 12 * glyph.u; radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u; startAngle: 315; sweepAngle: 22.5 }
            }
        }

        // ---- Dial, Needle, Knob: track. Faint under a level; the whole
        // outline at 100 % when off or booting (the body's opacity dims
        // it). ----
        Shape {
            objectName: "arcTrack"
            anchors.fill: parent
            visible: glyph.hasArc && !glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: glyph.tint(glyph.outlineOnly ? 1.0 : glyph.trackOpacity)
                strokeWidth: glyph.arcStroke * glyph.u
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 12 * glyph.u; centerY: 12 * glyph.u
                    radiusX: glyph.arcRadius * glyph.u; radiusY: glyph.arcRadius * glyph.u
                    startAngle: 135; sweepAngle: 270
                }
            }
        }

        // ---- Dial, Needle, Knob: level, from 135 deg clockwise. At the
        // floor the SVG's zero-length dash still paints its round cap as a
        // dot; the minimum sweep keeps that. ----
        Shape {
            objectName: "arcLevel"
            anchors.fill: parent
            visible: glyph.hasArc && glyph.volumeShown
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: glyph.tint(glyph.levelOpacity)
                strokeWidth: glyph.arcStroke * glyph.u
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 12 * glyph.u; centerY: 12 * glyph.u
                    radiusX: glyph.arcRadius * glyph.u; radiusY: glyph.arcRadius * glyph.u
                    startAngle: 135; sweepAngle: Math.max(0.01, 270 * glyph.clampedFraction)
                }
            }
        }

        // ---- Dial: hub. ----
        Shape {
            objectName: "dialHub"
            anchors.fill: parent
            visible: glyph.isDial && !glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: glyph.tint(glyph.outlineOnly ? 1.0 : glyph.levelOpacity)
                PathAngleArc {
                    centerX: 12 * glyph.u; centerY: 12 * glyph.u
                    radiusX: glyph.hubRadius * glyph.u; radiusY: glyph.hubRadius * glyph.u
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        // ---- Needle: needle and hub in one outline. As two shapes they
        // would show through each other whenever the body is dimmed. ----
        Shape {
            objectName: "needle"
            anchors.fill: parent
            visible: glyph.isNeedle && !glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: glyph.color
                startX: glyph.pointerX(glyph.needleRoot, -1); startY: glyph.pointerY(glyph.needleRoot, -1)
                PathLine { x: glyph.pointerX(glyph.needleLength, -1); y: glyph.pointerY(glyph.needleLength, -1) }
                PathArc {
                    x: glyph.pointerX(glyph.needleLength, 1); y: glyph.pointerY(glyph.needleLength, 1)
                    radiusX: glyph.u; radiusY: glyph.u
                }
                PathLine { x: glyph.pointerX(glyph.needleRoot, 1); y: glyph.pointerY(glyph.needleRoot, 1) }
                PathArc {
                    x: glyph.pointerX(glyph.needleRoot, -1); y: glyph.pointerY(glyph.needleRoot, -1)
                    radiusX: glyph.hubRadius * glyph.u; radiusY: glyph.hubRadius * glyph.u
                    useLargeArc: true
                }
            }
        }

        // ---- Knob: the disc's outline with the notch in it. ----
        Shape {
            objectName: "knobDisc"
            anchors.fill: parent
            visible: glyph.isKnob && !glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: glyph.color
                startX: glyph.pointerX(glyph.notchMouth, 1); startY: glyph.pointerY(glyph.notchMouth, 1)
                PathArc {
                    x: glyph.pointerX(glyph.notchMouth, -1); y: glyph.pointerY(glyph.notchMouth, -1)
                    radiusX: glyph.fillRadius * glyph.u; radiusY: glyph.fillRadius * glyph.u
                    useLargeArc: true
                }
                // The notch's inner end is round, radius 1.
                PathLine { x: glyph.pointerX(1 + glyph.notchDepth, -1); y: glyph.pointerY(1 + glyph.notchDepth, -1) }
                PathArc {
                    x: glyph.pointerX(1 + glyph.notchDepth, 1); y: glyph.pointerY(1 + glyph.notchDepth, 1)
                    radiusX: glyph.u; radiusY: glyph.u
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: glyph.pointerX(glyph.notchMouth, 1); y: glyph.pointerY(glyph.notchMouth, 1) }
            }
        }

        // ---- Speaker: the body and the three waves, with the
        // design's coordinates on a grid of its own, a little smaller. ----
        Shape {
            objectName: "speaker"
            anchors.fill: parent
            anchors.margins: 12 * (glyph.u - glyph.speakerU)
            visible: glyph.isSpeaker && !glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: glyph.color
                startX: 2.6 * glyph.speakerU; startY: 8.8 * glyph.speakerU
                PathLine { x: 5.2 * glyph.speakerU; y: 8.8 * glyph.speakerU }
                PathLine { x: 9.2 * glyph.speakerU; y: 5.05 * glyph.speakerU }
                PathCubic { control1X: 9.8 * glyph.speakerU; control1Y: 4.55 * glyph.speakerU; control2X: 10.1 * glyph.speakerU; control2Y: 4.67 * glyph.speakerU; x: 10.1 * glyph.speakerU; y: 5.4 * glyph.speakerU }
                PathLine { x: 10.1 * glyph.speakerU; y: 18.6 * glyph.speakerU }
                PathCubic { control1X: 10.1 * glyph.speakerU; control1Y: 19.33 * glyph.speakerU; control2X: 9.8 * glyph.speakerU; control2Y: 19.45 * glyph.speakerU; x: 9.2 * glyph.speakerU; y: 18.95 * glyph.speakerU }
                PathLine { x: 5.2 * glyph.speakerU; y: 15.2 * glyph.speakerU }
                PathLine { x: 2.6 * glyph.speakerU; y: 15.2 * glyph.speakerU }
                PathCubic { control1X: 2.13 * glyph.speakerU; control1Y: 15.2 * glyph.speakerU; control2X: 1.9 * glyph.speakerU; control2Y: 14.97 * glyph.speakerU; x: 1.9 * glyph.speakerU; y: 14.5 * glyph.speakerU }
                PathLine { x: 1.9 * glyph.speakerU; y: 9.5 * glyph.speakerU }
                PathCubic { control1X: 1.9 * glyph.speakerU; control1Y: 9.03 * glyph.speakerU; control2X: 2.13 * glyph.speakerU; control2Y: 8.8 * glyph.speakerU; x: 2.6 * glyph.speakerU; y: 8.8 * glyph.speakerU }
            }
            ShapePath {
                strokeColor: glyph.waveColor(1)
                strokeWidth: 1.7 * glyph.speakerU
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: 12.95 * glyph.speakerU; startY: 9.6 * glyph.speakerU
                PathArc { x: 12.95 * glyph.speakerU; y: 14.4 * glyph.speakerU; radiusX: 3.65 * glyph.speakerU; radiusY: 3.65 * glyph.speakerU }
            }
            ShapePath {
                strokeColor: glyph.waveColor(2)
                strokeWidth: 1.7 * glyph.speakerU
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: 15.95 * glyph.speakerU; startY: 7 * glyph.speakerU
                PathArc { x: 15.95 * glyph.speakerU; y: 17 * glyph.speakerU; radiusX: 7.85 * glyph.speakerU; radiusY: 7.85 * glyph.speakerU }
            }
            ShapePath {
                strokeColor: glyph.waveColor(3)
                strokeWidth: 1.7 * glyph.speakerU
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: 18.95 * glyph.speakerU; startY: 4.6 * glyph.speakerU
                PathArc { x: 18.95 * glyph.speakerU; y: 19.4 * glyph.speakerU; radiusX: 11.3 * glyph.speakerU; radiusY: 11.3 * glyph.speakerU }
            }
        }

        // ---- Level: ring, always at 100 %. ----
        Shape {
            objectName: "levelRing"
            anchors.fill: parent
            visible: glyph.isLevel && !glyph.noAmp
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: glyph.color
                strokeWidth: glyph.ringStroke * glyph.u
                fillColor: "transparent"
                PathAngleArc {
                    centerX: 12 * glyph.u; centerY: 12 * glyph.u
                    radiusX: glyph.ringRadius * glyph.u; radiusY: glyph.ringRadius * glyph.u
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        // ---- Level: fill. Nothing at the floor (<= 0.001), the whole
        // disc at the ceiling (>= 0.999), a chord-cut segment between
        // (mockup fillPath()). ----
        Shape {
            objectName: "levelFillFull"
            anchors.fill: parent
            visible: glyph.isLevel && glyph.volumeShown && glyph.clampedFraction >= 0.999
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: glyph.tint(glyph.levelOpacity)
                PathAngleArc {
                    centerX: 12 * glyph.u; centerY: 12 * glyph.u
                    radiusX: glyph.fillRadius * glyph.u; radiusY: glyph.fillRadius * glyph.u
                    startAngle: 0; sweepAngle: 360
                }
            }
        }
        Shape {
            objectName: "levelFillPartial"
            anchors.fill: parent
            visible: glyph.isLevel && glyph.volumeShown
                && glyph.clampedFraction > 0.001 && glyph.clampedFraction < 0.999
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: glyph.tint(glyph.levelOpacity)
                startX: (12 - glyph.chordHalf) * glyph.u
                startY: glyph.chordY * glyph.u
                // SVG `A r r 0 <f > 0.5> 0`: sweep flag 0, through the
                // bottom of the disc.
                PathArc {
                    x: (12 + glyph.chordHalf) * glyph.u
                    y: glyph.chordY * glyph.u
                    radiusX: glyph.fillRadius * glyph.u
                    radiusY: glyph.fillRadius * glyph.u
                    useLargeArc: glyph.clampedFraction > 0.5
                    direction: PathArc.Counterclockwise
                }
                PathLine {
                    x: (12 - glyph.chordHalf) * glyph.u
                    y: glyph.chordY * glyph.u
                }
            }
        }
    }

    // ---- muted: the body through the slash's halo cut-out. ----
    Loader {
        objectName: "mutedCutout"
        anchors.fill: parent
        active: glyph.muted
        sourceComponent: Item {
            // The halo: the slash's line at stroke 5, round caps (mockup
            // slash()). Only its alpha is used.
            Shape {
                id: haloMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: "black"
                    strokeWidth: 5 * glyph.u
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    startX: glyph.slashFrom * glyph.u; startY: glyph.slashFrom * glyph.u
                    PathLine { x: glyph.slashTo * glyph.u; y: glyph.slashTo * glyph.u }
                }
            }

            MultiEffect {
                objectName: "mutedBody"
                anchors.fill: parent
                opacity: glyph.mutedWholeOpacity
                source: body
                maskEnabled: true
                maskSource: haloMask
                maskInverted: true
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }
    }

    // ---- muted: the slash itself, at 100 %. ----
    Shape {
        objectName: "slash"
        anchors.fill: parent
        visible: glyph.muted
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.color
            strokeWidth: 2 * glyph.u
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            startX: glyph.slashFrom * glyph.u; startY: glyph.slashFrom * glyph.u
            PathLine { x: glyph.slashTo * glyph.u; y: glyph.slashTo * glyph.u }
        }
    }
}
