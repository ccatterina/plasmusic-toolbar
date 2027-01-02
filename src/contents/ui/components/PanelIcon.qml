import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

Item {
    enum Type {
        Icon,
        Image
    }

    id: root
    property int type: PanelIcon.Type.Icon
    property var imageUrl: null
    property var imageRadius: null
    property var icon: null
    property real size: Kirigami.Units.iconSizes.medium
    property bool extractColors: false
    property bool imageReady: imageComponent.status == Image.Ready
    property string imageColor: imageColors.dominant
    property bool fallbackToIconWhenImageNotAvailable: false
    property bool _grabInProgress: false
    property bool _grabQueued: false
    property string _lastExtractedSource: ""
    visible: type === PanelIcon.Type.Icon || imageReady || (fallbackToIconWhenImageNotAvailable && !imageReady)

    onExtractColorsChanged: {
        if (extractColors) {
            scheduleColorUpdate();
        }
    }

    onTypeChanged: {
        if (type === PanelIcon.Type.Image && extractColors) {
            scheduleColorUpdate();
        }
    }

    function scheduleColorUpdate() {
        if (!root.extractColors || root.type !== PanelIcon.Type.Image) {
            return;
        }
        colorUpdateTimer.restart();
    }

    function performColorGrab() {
        if (!root.extractColors || root.type !== PanelIcon.Type.Image) {
            return;
        }
        if (imageComponent.status !== Image.Ready || !imageComponent.visible
                || imageComponent.width < 1 || imageComponent.height < 1
                || !root.Window.window || !root.Window.window.visible) {
            return;
        }
        if (root._grabInProgress) {
            root._grabQueued = true;
            return;
        }
        const currentSource = String(imageComponent.source);
        root._grabInProgress = true;
        const started = imageComponent.grabToImage(function(result) {
            if (!root) {
                return;
            }
            root._grabInProgress = false;
            if (result && root.extractColors) {
                root._lastExtractedSource = currentSource;
                imageColors.source = result.image;
            }
            if (root._grabQueued) {
                root._grabQueued = false;
                colorUpdateTimer.restart();
            }
        }, Qt.size(128, 128));
        if (!started) {
            root._grabInProgress = false;
        }
    }

    implicitHeight: size
    implicitWidth: {
        if (type === PanelIcon.Type.Image && imageReady && imageComponent.implicitHeight > 0) {
            return size * (imageComponent.implicitWidth / imageComponent.implicitHeight);
        } else {
            return size;
        }
    }

    Kirigami.Icon {
        visible: type === PanelIcon.Type.Icon || (fallbackToIconWhenImageNotAvailable && !imageReady)
        id: iconComponent
        source: root.icon
        anchors.fill: parent
        color: Kirigami.Theme.textColor
    }

    Timer {
        id: imageStatusTimer
        interval: 500
        onTriggered: {
            imageReady = imageComponent.status === Image.Ready
        }
    }

    Timer {
        id: colorUpdateTimer
        interval: 50
        repeat: false
        onTriggered: root.performColorGrab()
    }

    Connections {
        target: root.Window.window
        function onVisibleChanged() {
            if (root.Window.window && root.Window.window.visible
                    && String(imageComponent.source) !== root._lastExtractedSource) {
                root.scheduleColorUpdate();
            }
        }
    }

    Image {
        id: imageComponent
        visible: type === PanelIcon.Type.Image
        anchors.fill: parent
        sourceSize: Qt.size(root.implicitWidth * Screen.devicePixelRatio, root.implicitHeight * Screen.devicePixelRatio)
        source: root.imageUrl
        fillMode: Image.PreserveAspectFit
        onSourceChanged: {
            root._lastExtractedSource = "";
        }
        onStatusChanged: {
            imageStatusTimer.restart();
            if (status === Image.Ready) {
                root.scheduleColorUpdate();
            }
        }

        // update color when image becomes visible, otherwise we get black color
        // sometimes, specially when the widget first loads
        onVisibleChanged: {
            if (visible && status === Image.Ready
                    && String(imageComponent.source) !== root._lastExtractedSource) {
                root.scheduleColorUpdate();
            }
        }
        onWidthChanged: {
            if (width >= 1 && height >= 1 && status === Image.Ready
                    && String(imageComponent.source) !== root._lastExtractedSource) {
                root.scheduleColorUpdate();
            }
        }
        onHeightChanged: {
            if (width >= 1 && height >= 1 && status === Image.Ready
                    && String(imageComponent.source) !== root._lastExtractedSource) {
                root.scheduleColorUpdate();
            }
        }

        // enables round corners while the radius is set
        // ref: https://stackoverflow.com/questions/6090740/image-rounded-corners-in-qml
        layer.enabled: imageRadius > 0
        layer.textureSize: Qt.size(root.implicitWidth * Screen.devicePixelRatio, root.implicitHeight * Screen.devicePixelRatio)
        layer.effect: OpacityMask {
            maskSource: Item {
                width: imageComponent.width
                height: imageComponent.height
                Rectangle {
                    anchors.fill: parent
                    radius: imageRadius
                }
            }
        }
    }

    Kirigami.ImageColors {
        id: imageColors
    }
}