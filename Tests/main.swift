// swiftc Cleaner4Xcode/Utils/*.swift Tests/main.swift -o build/check && build/check
import Foundation

let data = AppData()
let fm = FileManager.default
let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try fm.createDirectory(at: root, withIntermediateDirectories: false)
defer { try? fm.removeItem(at: root) }
let fixtures = [
  "Xcode/DerivedData/Café-123", "Xcode/DerivedData/Other",
  "Xcode/iOS DeviceSupport/iPhone", "Xcode/watchOS DeviceSupport/Watch",
  "Xcode/Archives/2026-11-11/项目A.xcarchive", "Xcode/Archives/2026-11-11/项目B.xcarchive",
  "CoreSimulator/Devices/UUID-123", "CoreSimulator/Caches/dyld/iOS-27/cache",
  "Xcode/UserData/Previews/Simulator Devices/UUID-456"
]
for path in fixtures {
  let dir = root.appendingPathComponent(path)
  try fm.createDirectory(at: dir, withIntermediateDirectories: true)
  if path.contains("UUID") {
    try PropertyListSerialization.data(fromPropertyList: ["name":"iPhone 17", "runtime":"sim.iOS-27-0"],
                                       format: .xml, options: 0).write(to: dir.appendingPathComponent("device.plist"))
  }
}
data.isAnalyzing = true
for (analysis, path) in data.groups {
  try data.analyzeGroup(analysis: analysis, developerPath: root.appendingPathComponent(path).path)
}
let timeout = Date().addingTimeInterval(10)
while data.isAnalyzing && Date() < timeout { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
precondition(data.isAnalyzed && data.totalCount == fixtures.count)
for (analysis, query) in [(data.derivedData,"  CAFE  123 "), (data.deviceSupport,"ios iphone"),
                          (data.archives,"11-11 项目a"), (data.simulators,"uuid-123 17"),
                          (data.previews,"IPHONE 27.0"), (data.coreSimulatorCaches,"27 cache")] {
  analysis.query = query
  let results = analysis.results
  precondition(results.items.count == 1, query)
  if !analysis.groupedItems.isEmpty {
    precondition(results.groups.count == 1 && results.groups[0].items.map(\.id) == results.items.map(\.id))
  }
  analysis.query = "no-such-result"
  precondition(analysis.results.items.isEmpty && analysis.results.groups.isEmpty)
  analysis.query = " "
  precondition(analysis.results.items.count == analysis.itemsCount)
}
print("All six categories passed")

// Exercise batch selection with stale IDs, a hidden sibling, and a missing file.
let batch = Analysis(group: .archives)
for name in ["Match1", "Match2", "MatchMissing", "Keep"] {
  let dir = root.appendingPathComponent("CleanerTest-\(UUID().uuidString)")
  if name != "MatchMissing" {
    try fm.createDirectory(at: dir, withIntermediateDirectories: false)
  }
  let item = AssetItem(path: dir.path, displayName: name, totalSize: 10, modifyDate: Date(),
                       groupLabel: name == "Match1" ? "Section A" : "Section B")
  batch.items.append(item)
  batch.groupItem(item)
  batch.totalSize += item.totalSize
}
let allIDs = Set(batch.items.map(\.id))
batch.query = "match"
precondition(batch.results.selected(allIDs).count == 3)
let original = batch.items
var finished = false
Task { @MainActor in
  let errors = await batch.trash(allIDs)
  precondition(errors.count == 1 && errors[0].contains("MatchMissing"))
  precondition(batch.items.map(\.displayName) == ["MatchMissing", "Keep"])
  precondition(batch.totalSize == 20 && batch.groupedItems.count == 1 && batch.groupedItems[0].totalSize == 20)
  precondition(!fm.fileExists(atPath: original[0].path) && !fm.fileExists(atPath: original[1].path))
  precondition(fm.fileExists(atPath: original[3].path))
  finished = true
}
let deadline = Date().addingTimeInterval(10)
while !finished && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
precondition(finished)
print("Batch trash passed")
