// atomOS's own widgets: id, its file here, its name and description (i18n
// keys), the sizes it comes in. Widgets by other developers are found in
// widget folders (Widgets.qml, docs/widgets.md).
var BUILT_IN = [
  { id: "atom.battery", file: "BatteryWidget.qml", name: "widgets.battery", description: "widgets.batteryDetail", sizes: ["small", "medium"] },
  { id: "atom.batterytime", file: "BatteryTimeWidget.qml", name: "widgets.batteryTime", description: "widgets.batteryTimeDetail", sizes: ["small"] },
  { id: "atom.cpu", file: "CpuWidget.qml", name: "widgets.cpu", description: "widgets.cpuDetail", sizes: ["small", "medium"] },
  { id: "atom.gpu", file: "GpuWidget.qml", name: "widgets.gpu", description: "widgets.gpuDetail", sizes: ["small", "medium"] },
  { id: "atom.memory", file: "MemoryWidget.qml", name: "widgets.memory", description: "widgets.memoryDetail", sizes: ["small"] },
  { id: "atom.storage", file: "StorageWidget.qml", name: "widgets.storage", description: "widgets.storageDetail", sizes: ["small"] }
]
if (typeof module !== "undefined") module.exports = { BUILT_IN: BUILT_IN }
