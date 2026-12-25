#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

name="Cleaner for Xcode"
bundle_id="local.cleaner.XcodeCleaner"
product="$PWD/build/Build/Products/Release/$name.app"
install_dir="$HOME/Applications"
target="$install_dir/$name.app"

echo "正在构建 $name Release…"
xcodebuild -quiet -project Cleaner4Xcode.xcodeproj -scheme "$name" -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$PWD/build" build

mkdir -p "$install_dir"
stage=$(mktemp -d "$install_dir/.XcodeCleaner.XXXXXX")
trap 'rm -rf "$stage"' EXIT
candidate="$stage/$name.app"
ditto "$product" "$candidate"
codesign --verify --strict "$candidate"
test -x "$candidate/Contents/MacOS/$name"

# Only quit and replace this local build, leaving /Applications untouched.
swift - "$candidate" "$target" "$bundle_id" <<'SWIFT'
import AppKit

let files = FileManager.default
let source = URL(fileURLWithPath: CommandLine.arguments[1])
let target = URL(fileURLWithPath: CommandLine.arguments[2])
let identifier = CommandLine.arguments[3]
let installed = files.fileExists(atPath: target.path)
guard Bundle(url: source)?.bundleIdentifier == identifier,
      !installed || Bundle(url: target)?.bundleIdentifier == identifier,
      (try? files.destinationOfSymbolicLink(atPath: target.path)) == nil else {
    fputs("应用标识不匹配或安装目标是符号链接，已停止安装。\n", stderr)
    exit(1)
}

let legacy = target.deletingLastPathComponent().appendingPathComponent("Xcode Cleaner.app")
let migrate = !installed && Bundle(url: legacy)?.bundleIdentifier == identifier
    && (try? files.destinationOfSymbolicLink(atPath: legacy.path)) == nil
let current = migrate ? legacy : target
let running = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
    .filter { $0.bundleURL?.standardizedFileURL.path == current.standardizedFileURL.path }
for app in running { app.terminate() }
let deadline = Date().addingTimeInterval(15)
while running.contains(where: { !$0.isTerminated }) {
    guard Date() < deadline else {
        fputs("Cleaner for Xcode 仍在运行，已停止安装。\n", stderr)
        exit(1)
    }
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
}
if installed {
    _ = try files.replaceItemAt(target, withItemAt: source)
} else {
    try files.moveItem(at: source, to: target)
    if migrate { try files.trashItem(at: legacy, resultingItemURL: nil) }
}
SWIFT

codesign --verify --strict "$target"
echo "构建产物 $product"
open "$target"
echo "已安装并打开 $target"
