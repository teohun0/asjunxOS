import QtQuick
import qs.Commons as Commons

// atomOS: a small history bar chart (0 to 100), newest on the right.
Item {
  id: spark
  property var values: []
  property color color: Commons.Color.accent
  Row {
    anchors.bottom: parent.bottom
    anchors.right: parent.right
    spacing: 2
    Repeater {
      model: spark.values
      Rectangle {
        required property var modelData
        anchors.bottom: parent ? parent.bottom : undefined
        width: Math.max(2, (spark.width - 2 * 19) / 20)
        height: Math.max(2, spark.height * Math.max(0, Math.min(100, modelData)) / 100)
        color: spark.color
      }
    }
  }
}
