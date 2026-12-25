//
//  DataStore.swift
//  Cleaner4Xcode
//
//  Created by Baye Wayly on 2019/9/23.
//  Copyright © 2019 Baye. All rights reserved.
//
import Cocoa
import Combine
import Foundation
import SwiftUI


let XCODE_NOT_FOUND = NSLocalizedString("xcode_not_found_title", comment: "Shows when xcode not found")
let XCODE_NOT_FOUND_MSG = NSLocalizedString("xcode_not_found_body", comment:"No Xcode installation found in selected directory, it's usually at HOME/Library/Developer.")
let CHOOSE_DEVELOPER_DIR = NSLocalizedString("developer_auth_title", comment: "")
let CHOOSE_DEVELOPER_DIR_TIP = NSLocalizedString("developer_auth_tip", comment: "")
let XCODE_CHOOSE_LOCATION = NSLocalizedString("welcome.button_change_location", comment: "")


class Analysis: ObservableObject {
  let group: AssetsCategory
  @Published var query = ""
  
  @Published var itemsCount: Int = 0
  @Published var analyzedCount: Int = 0
  
  @Published var totalSize: UInt64 = 0
  @Published var items = [AssetItem]()
  @Published var groupedItems = [AnalysisItemGroup]()

  var progress: Double {
    return itemsCount == 0 ? 1 : Double(analyzedCount) / Double(itemsCount)
  }

  init(group: AssetsCategory) {
    self.group = group
  }
  
  func groupItem(_ item: AssetItem) {
    if let groupLabel = item.groupLabel {
      if let first = groupedItems.firstIndex(where: {$0.group == groupLabel}) {
        groupedItems[first].items.append(item)
        groupedItems[first].totalSize += item.totalSize
        
      } else {
        groupedItems.append(AnalysisItemGroup(group: groupLabel, totalSize: item.totalSize, items: [item]))
      }
    }
  }
}

struct AnalysisItemGroup: Identifiable {
  var group: String
  
  var id: String {
    group
  }
  
  var totalSize: UInt64
  var items: [AssetItem]
}



extension Analysis {
  struct Results {
    let items: [AssetItem]
    let groups: [AnalysisItemGroup]

    func selected(_ ids: Set<UUID>) -> [AssetItem] {
      items.filter { ids.contains($0.id) }
    }
  }

  var results: Results {
    let terms = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    guard !terms.isEmpty else { return Results(items: items, groups: groupedItems) }

    let matches = items.filter { item in
      let fields = [item.displayName, item.groupLabel ?? "", (item.path as NSString).lastPathComponent]
      return terms.allSatisfy { term in
        fields.contains { $0.localizedStandardContains(term) }
      }
    }
    let ids = Set(matches.map(\.id))
    let sections = groupedItems.compactMap { group -> AnalysisItemGroup? in
      let rows = group.items.filter { ids.contains($0.id) }
      guard !rows.isEmpty else { return nil }
      return AnalysisItemGroup(group: group.group, totalSize: rows.reduce(0) { $0 + $1.totalSize }, items: rows)
    }
    return Results(items: matches, groups: sections)
  }

  // Resolve IDs against the current filter before starting any file operations.
  @MainActor
  func trash(_ ids: Set<UUID>) async -> [String] {
    let targets = results.selected(ids)
    let (removed, errors) = await Task.detached(priority: .userInitiated) {
      var removed = Set<UUID>()
      var errors = [String]()
      for item in targets {
        do {
          try FileManager.default.trashItem(at: URL(fileURLWithPath: item.path), resultingItemURL: nil)
          removed.insert(item.id)
        } catch {
          errors.append("\(item.displayName) — \(error.localizedDescription)")
        }
      }
      return (removed, errors)
    }.value

    items.removeAll { removed.contains($0.id) }
    totalSize = items.reduce(0) { $0 + $1.totalSize }
    groupedItems = groupedItems.compactMap { group in
      let remaining = group.items.filter { !removed.contains($0.id) }
      guard !remaining.isEmpty else { return nil }
      return AnalysisItemGroup(group: group.group, totalSize: remaining.reduce(0) { $0 + $1.totalSize }, items: remaining)
    }
    return errors
  }
}
