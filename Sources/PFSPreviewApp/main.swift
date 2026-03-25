import AppKit
import Foundation
import PFSCore
import SwiftUI

@main
struct PFSPreviewApp: App {
    @StateObject private var model = PreviewModel()

    init() {
        let arguments = CommandLine.arguments.dropFirst()
        if let firstPath = arguments.first {
            _model = StateObject(wrappedValue: PreviewModel(initialPath: firstPath))
        }
    }

    var body: some Scene {
        WindowGroup("PFS Preview") {
            ContentView(model: model)
                .frame(minWidth: 980, minHeight: 680)
        }
    }
}

@MainActor
final class PreviewModel: ObservableObject {
    @Published var imagePath: String
    @Published var partitions: [PartitionPreview] = []
    @Published var selectedPartitionID: String?
    @Published var errorMessage: String?
    @Published var isLoading = false

    init(initialPath: String? = nil) {
        if let initialPath {
            self.imagePath = initialPath
        } else {
            self.imagePath = PreviewModel.defaultImagePath()
        }

        if !self.imagePath.isEmpty {
            Task { await loadImage() }
        }
    }

    var selectedPartition: PartitionPreview? {
        guard let selectedPartitionID else {
            return partitions.first
        }
        return partitions.first(where: { $0.id == selectedPartitionID }) ?? partitions.first
    }

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = []
        panel.prompt = "Open HDF"

        if panel.runModal() == .OK, let url = panel.url {
            imagePath = url.path
            Task { await loadImage() }
        }
    }

    func loadImage() async {
        guard !imagePath.isEmpty else {
            errorMessage = "Choose an HDF image to inspect."
            partitions = []
            selectedPartitionID = nil
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let image = try PFSImage.open(at: URL(fileURLWithPath: imagePath))
            let partitionTable = try image.readPartitionTable()

            let previews = partitionTable.partitions.map { partition in
                let partitionImage = PFSPartitionImage(imageURL: image.url, partition: partition)

                do {
                    let volume = try partitionImage.inspectVolume()
                    return PartitionPreview(
                        id: partition.name,
                        name: partition.name,
                        dosType: partition.dosTypeString,
                        cylinderRange: "\(partition.lowCylinder)-\(partition.highCylinder)",
                        volumeName: volume.volumeName,
                        parseError: nil,
                        metadataSummary: Dictionary(grouping: volume.metadataBlocks, by: \.kind)
                            .map { key, value in "\(key.rawValue)=\(value.count)" }
                            .sorted()
                            .joined(separator: ", "),
                        rootEntries: volume.rootEntries.map {
                            EntryPreview(
                                name: $0.name,
                                kind: $0.kind.rawValue,
                                companionName: $0.companionName,
                                canonicalReference: $0.canonicalObjectReference,
                                itemIdentifier: $0.itemIdentifier,
                                source: $0.directoryBlockRecord == nil ? "heuristic" : "structured"
                            )
                        }
                    )
                } catch {
                    return PartitionPreview(
                        id: partition.name,
                        name: partition.name,
                        dosType: partition.dosTypeString,
                        cylinderRange: "\(partition.lowCylinder)-\(partition.highCylinder)",
                        volumeName: nil,
                        parseError: error.localizedDescription,
                        metadataSummary: nil,
                        rootEntries: []
                    )
                }
            }

            partitions = previews
            selectedPartitionID = previews.first?.id
            errorMessage = nil
        } catch {
            partitions = []
            selectedPartitionID = nil
            errorMessage = error.localizedDescription
        }
    }

    private static func defaultImagePath() -> String {
        let stablePath = "/Users/limi/Library/Mobile Documents/com~apple~CloudDocs/Developer/AmigaVision-Output/!Backup/games/Amiga/AmigaVision.hdf"
        if FileManager.default.fileExists(atPath: stablePath) {
            return stablePath
        }
        return ""
    }
}

struct PartitionPreview: Identifiable, Sendable {
    let id: String
    let name: String
    let dosType: String
    let cylinderRange: String
    let volumeName: String?
    let parseError: String?
    let metadataSummary: String?
    let rootEntries: [EntryPreview]
}

struct EntryPreview: Identifiable, Sendable {
    let name: String
    let kind: String
    let companionName: String?
    let canonicalReference: UInt32?
    let itemIdentifier: String
    let source: String

    var id: String { itemIdentifier }
}

struct ContentView: View {
    @ObservedObject var model: PreviewModel

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    TextField("Image path", text: $model.imagePath)
                        .textFieldStyle(.roundedBorder)
                    Button("Open…") {
                        model.chooseImage()
                    }
                    Button("Reload") {
                        Task { await model.loadImage() }
                    }
                    .keyboardShortcut("r", modifiers: [.command])
                }

                if let errorMessage = model.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }

                if model.isLoading {
                    ProgressView()
                }

                List(selection: $model.selectedPartitionID) {
                    ForEach(model.partitions) { partition in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(partition.name)
                                .font(.headline)
                            Text("DOS \(partition.dosType)  Cyl \(partition.cylinderRange)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let volumeName = partition.volumeName {
                                Text(volumeName)
                                    .font(.caption)
                            } else if let parseError = partition.parseError {
                                Text(parseError)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                        .tag(partition.id)
                    }
                }
            }
            .padding()
        } detail: {
            if let partition = model.selectedPartition {
                PartitionDetailView(partition: partition)
            } else {
                PlaceholderView(title: "No Partition Selected", subtitle: "Choose a parsed partition to inspect.")
            }
        }
    }
}

struct PartitionDetailView: View {
    let partition: PartitionPreview

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(partition.name)
                    .font(.largeTitle)
                if let volumeName = partition.volumeName {
                    Text("Volume \(volumeName)")
                        .foregroundStyle(.secondary)
                }
                Text("DOS \(partition.dosType)  Cylinders \(partition.cylinderRange)")
                    .foregroundStyle(.secondary)
                if let metadataSummary = partition.metadataSummary {
                    Text(metadataSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let parseError = partition.parseError {
                    Text(parseError)
                        .foregroundStyle(.red)
                }
            }

            if partition.rootEntries.isEmpty {
                Spacer()
                PlaceholderView(title: "No Root Entries", subtitle: "This partition has no parsed root entries yet.")
                Spacer()
            } else {
                Table(partition.rootEntries) {
                    TableColumn("Name") { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.name)
                            if let companionName = entry.companionName {
                                Text("Companion: \(companionName)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    TableColumn("Kind", value: \.kind)
                    TableColumn("Source", value: \.source)
                    TableColumn("Canonical Ref") { entry in
                        Text(entry.canonicalReference.map(String.init) ?? "-")
                    }
                    TableColumn("Item ID") { entry in
                        Text(entry.itemIdentifier)
                            .font(.caption2.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .padding()
    }
}

struct PlaceholderView: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.title2.weight(.semibold))
            Text(subtitle)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
