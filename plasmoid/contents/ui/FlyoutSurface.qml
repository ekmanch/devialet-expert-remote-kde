// The background of the flyout and the OSD: a rounded rectangle filled along a
// line from surfaceTop to surfaceEnd (design, Foundations page). Only Dark has two
// different colours; in the other themes the fill is flat.
//
// A Shape because Rectangle.gradient only runs straight down or across. The
// gradient line is the CSS one: through the centre, just long enough for the
// corners to get the first and last colour.

import QtQuick
import QtQuick.Shapes

Shape {
    id: surface

    required property FlyoutPalette colors
    property real radius: 0

    // Of the gradient, as in CSS: 180 is straight down.
    property real degrees: 165
    readonly property real angle: surface.degrees * Math.PI / 180
    readonly property real dirX: Math.sin(surface.angle)
    readonly property real dirY: -Math.cos(surface.angle)
    readonly property real halfLine: (Math.abs(surface.width * surface.dirX) + Math.abs(surface.height * surface.dirY)) / 2

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: surface.width / 2 - surface.dirX * surface.halfLine
            y1: surface.height / 2 - surface.dirY * surface.halfLine
            x2: surface.width / 2 + surface.dirX * surface.halfLine
            y2: surface.height / 2 + surface.dirY * surface.halfLine
            GradientStop { position: 0; color: surface.colors.surfaceTop }
            GradientStop { position: 0.87; color: surface.colors.surfaceEnd }
        }
        PathRectangle {
            width: surface.width
            height: surface.height
            radius: surface.radius
        }
    }
}
