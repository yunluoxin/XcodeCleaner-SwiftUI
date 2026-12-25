import SwiftUI

struct ResultsTableView: View {
  @ObservedObject var analysis: Analysis
  @EnvironmentObject private var data: AppData
  @FocusState private var focused: Bool
  @State private var selection = Set<UUID>()
  @State private var failure: String?

  var body: some View {
    let results = analysis.results
    let selected = results.selected(selection)
    let allSelected = !selected.isEmpty && selected.count == results.items.count
    VStack(spacing: 0) {
      Divider()
      ScrollViewReader { proxy in
        List {
          // Keep the field in a stable section even when the first matching group changes.
          Section {
            searchField(count: results.items.count)
              .id("category-search")
              .listRowSeparator(.hidden)
              .padding(.vertical, 5)
            ForEach(results.groups.first?.items ?? results.items) { row($0) }
          } header: {
            if let first = results.groups.first {
              Text(first.group)
            }
          }
          ForEach(results.groups.dropFirst()) { group in
            Section(group.group) {
              ForEach(group.items) { row($0) }
            }
          }
        }
        .background {
          Button("Search (⌘F)") {
            proxy.scrollTo("category-search", anchor: .top)
            DispatchQueue.main.async { focused = true }
          }
          .keyboardShortcut("f")
          .hidden()
        }
        .overlay {
          if results.items.isEmpty {
            if data.isAnalyzing { ProgressView() }
            else if !data.isAnalyzed { Text("Scan from Welcome to see items.") }
            else if analysis.items.isEmpty { Text("No items in this category.") }
            else { Text("No matching items") }
          }
        }
      }
      Divider()
      HStack(spacing: 12) {
        Button {
          selection = allSelected ? [] : Set(results.items.map(\.id))
        } label: {
          Text(allSelected ? "Deselect all" : "Select results")
        }
        .disabled(results.items.isEmpty)
        if data.isTrashing {
          ProgressView().controlSize(.small)
          Text("Moving to Trash…")
        } else {
          HStack(spacing: 4) {
            Text("Selected")
            Text(verbatim: "\(selected.count) · \(humanize(selected.reduce(0) { $0 + $1.totalSize }))")
          }
          .monospacedDigit()
          .foregroundStyle(.secondary)
        }
        Spacer()
        Button(role: .destructive) { trash(selection) } label: {
          Label("Move to Trash", systemImage: "trash")
        }
        .buttonStyle(.borderedProminent)
        .tint(.pink)
        .disabled(selected.isEmpty)
      }
      .padding(.horizontal)
      .padding(.vertical, 10)
      .background(.bar)
    }
    .disabled(data.isTrashing)
    .onChange(of: analysis.query) { _ in selection.removeAll() }
    .alert("Some items could not be moved to Trash", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
      Button("OK") { failure = nil }
    } message: { Text(verbatim: failure ?? "") }
  }

  private func searchField(count: Int) -> some View {
    HStack {
      Button { focused = true } label: {
        Image(systemName: "magnifyingglass")
      }
        .help("Search (⌘F)")
      TextField("Search this category", text: $analysis.query)
        .textFieldStyle(.plain)
        .foregroundStyle(.primary)
        .tint(.pink)
        .focused($focused)
        .onExitCommand { analysis.query = "" }
      Text(verbatim: "\(count) / \(analysis.items.count)")
        .font(.caption.monospacedDigit())
      if !analysis.query.isEmpty {
        Button { analysis.query = ""; focused = true } label: {
          Image(systemName: "xmark.circle.fill")
        }
        .help("Clear search")
      }
    }
    .buttonStyle(.plain)
    .foregroundStyle(.secondary)
    .padding(.horizontal, 15)
    .frame(minHeight: 32)
    .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 15))
    .overlay {
      RoundedRectangle(cornerRadius: 15)
        .strokeBorder(.pink.opacity(focused ? 0.65 : 0), lineWidth: 1.5)
        .allowsHitTesting(false)
    }
    .contentShape(Rectangle())
    .onTapGesture { focused = true }
  }

  private func trash(_ ids: Set<UUID>) {
    guard !data.isTrashing, !ids.isEmpty else { return }
    data.isTrashing = true
    Task { @MainActor in
      defer { data.isTrashing = false }
      let errors = await analysis.trash(ids)
      selection.formIntersection(analysis.items.map(\.id))
      if !errors.isEmpty {
        failure = errors.prefix(5).joined(separator: "\n") + (errors.count > 5 ? "\n… (\(errors.count))" : "")
      }
    }
  }

  private func row(_ item: AssetItem) -> some View {
    ItemRow(item: item, isSelected: Binding(
      get: { selection.contains(item.id) },
      set: { if $0 { selection.insert(item.id) } else { selection.remove(item.id) } }
    ), onReveal: {
      NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
    }, onTrash: { trash([item.id]) })
    .help(item.path)
  }
}
