import QtQuick
import qs.DCommon.Common

// A strip of what a view has scrolled past, blurred and dissolved toward the strip's top.
// Sits right above a clipping view, declared before whatever floats over that space. DTopFade puts one inside any view
Item {
    id: root

    required property Flickable target
    // Inside the view the strip covers rows still in view, so it comes in over the first stretch scrolled
    property bool inside: false
    readonly property real resolutionScale: 0.5
    readonly property bool painting: loader.item?.painting ?? false

    Loader {
        id: loader

        anchors.fill: parent
        // A scrolled page kept out of sight must not hold its textures
        active: Style.scrollShadowsEnabled && root.visible && root.height > 0 && root.target.contentY > root.target.originY
        sourceComponent: Item {
            id: stripItem

            readonly property real pixelRatio: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
            DEdgeFadeGeometry {
                id: placement
                strip: stripItem
                view: root.target
                pixelRatio: stripItem.pixelRatio
            }
            readonly property rect grid: placement.grid
            readonly property size texels: Qt.size(Math.max(1, Math.round(grid.width * root.resolutionScale)), Math.max(1, Math.round(grid.height * root.resolutionScale)))
            // OpenGL textures are filled upside down, which flips how an edge through pixel centres rounds
            readonly property real tie: GraphicsInfo.api === GraphicsInfo.OpenGL ? 0.01 / pixelRatio : 0
            readonly property real strength: root.inside ? Math.min(1, (root.target.contentY - root.target.originY) / root.height) : 1
            readonly property real sigma: texels.height * 0.16 * strength
            readonly property bool painting: GraphicsInfo.api !== GraphicsInfo.Software && picture.status !== ShaderEffect.Error

            // An item view builds no delegates outside itself unless told to
            Binding {
                target: root.target
                property: "displayMarginBeginning"
                value: root.height
                when: root.target.displayMarginBeginning !== undefined
            }

            ShaderEffectSource {
                id: content

                readonly property point origin: placement.origin

                sourceItem: root.target.contentItem
                sourceRect: Qt.rect(origin.x, origin.y - stripItem.tie, picture.width, picture.height)
                textureSize: stripItem.texels
                visible: false
            }

            ShaderEffect {
                id: columnPass

                readonly property ShaderEffectSource source: content
                readonly property real columns: 1
                readonly property real sigma: stripItem.sigma
                readonly property real strength: stripItem.strength
                readonly property size texels: stripItem.texels

                width: picture.width
                height: picture.height
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: stripItem.texels
                fragmentShader: picture.fragmentShader
            }

            ShaderEffect {
                id: picture

                readonly property ShaderEffect source: columnPass
                readonly property real columns: 0
                readonly property real sigma: stripItem.sigma
                readonly property real strength: stripItem.strength
                readonly property size texels: stripItem.texels

                x: stripItem.grid.x
                y: stripItem.grid.y
                width: stripItem.grid.width / stripItem.pixelRatio
                height: stripItem.grid.height / stripItem.pixelRatio
                fragmentShader: Qt.resolvedUrl("../Shaders/qsb/edge_blur.frag.qsb")
            }
        }
    }
}
