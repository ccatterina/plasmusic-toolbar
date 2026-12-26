import QtQuick 2.15
import QtQuick.Layouts 1.15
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
    // in a vertical panel the width is limited, so a wide image gets less tall instead of wider
    property bool vertical: false
    property bool imageReady: imageComponent.status == Image.Ready
    property string imageColor: imageColors.dominant
    property bool fallbackToIconWhenImageNotAvailable: false
    visible: type === PanelIcon.Type.Icon || imageReady || (fallbackToIconWhenImageNotAvailable && !imageReady)

    readonly property real aspectRatio: {
        if (type === PanelIcon.Type.Image && imageReady && imageComponent.implicitHeight > 0) {
            return imageComponent.implicitWidth / imageComponent.implicitHeight;
        } else {
            return 1;
        }
    }
    implicitWidth: vertical ? Math.min(size, size * aspectRatio) : size * aspectRatio
    implicitHeight: vertical ? Math.min(size, size / aspectRatio) : size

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

    Image {
        id: imageComponent
        visible: type === PanelIcon.Type.Image
        anchors.fill: parent
        // only the height: the width follows the image, using implicitWidth here would be a binding loop
        sourceSize.height: root.size * Screen.devicePixelRatio
        source: root.imageUrl
        fillMode: Image.PreserveAspectFit
        onStatusChanged: {
            imageStatusTimer.restart()
            if (status === Image.Ready) imageColors.update()
        }

        // update color when image becomes visible, otherwise we get black color
        // sometimes, specially when the widget first loads
        onVisibleChanged: {
            if (status === Image.Ready) imageColors.update()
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
        source: imageComponent
    }
}