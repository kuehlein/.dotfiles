import QtQuick
import ".."

Text {
    text: Time.time
    color: Config.colors.text
    font.pixelSize: Config.settings.bar.fontSize
    font.family: fontMonaco.name
    font.styleStrategy: Font.NoAntialias // crisp aliased text, Win95-style
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
