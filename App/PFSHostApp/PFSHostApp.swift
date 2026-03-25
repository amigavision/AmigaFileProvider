import AppKit
import FileProvider
import SwiftUI

@main
struct PFSHostApp: App {
    @StateObject private var model = HostAppModel()

    var body: some Scene {
        WindowGroup("Amiga File Provider") {
            HostAppView(model: model)
                .frame(minWidth: 760, minHeight: 520)
        }
    }
}

@MainActor
final class HostAppModel: ObservableObject {
    @Published var selectedURL: URL?
    @Published var selectedPartitionName: String = "DH0"
    @Published var statusMessage: String = "Choose an HDF image and install the File Provider domain."
    @Published var installedDomains: [String] = []

    private let store = PFSBookmarkStore()

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let url = panel.url {
            selectedURL = url
            statusMessage = "Selected \(url.lastPathComponent)"
        }
    }

    func saveSelection() {
        guard let selectedURL else {
            statusMessage = "Choose an HDF image first."
            return
        }

        do {
            try store.saveImageBookmark(url: selectedURL, partitionName: selectedPartitionName.isEmpty ? nil : selectedPartitionName)
            statusMessage = "Saved bookmark for \(selectedURL.lastPathComponent)"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func installDomain() {
        let domain = NSFileProviderDomain(
            identifier: NSFileProviderDomainIdentifier(PFSAppConfiguration.domainIdentifier),
            displayName: PFSAppConfiguration.domainDisplayName
        )

        NSFileProviderManager.add(domain) { [weak self] error in
            DispatchQueue.main.async {
                self?.statusMessage = error?.localizedDescription ?? "Installed File Provider domain."
                self?.refreshDomains()
            }
        }
    }

    func removeDomain() {
        let domain = NSFileProviderDomain(
            identifier: NSFileProviderDomainIdentifier(PFSAppConfiguration.domainIdentifier),
            displayName: PFSAppConfiguration.domainDisplayName
        )

        NSFileProviderManager.remove(domain) { [weak self] error in
            DispatchQueue.main.async {
                self?.statusMessage = error?.localizedDescription ?? "Removed File Provider domain."
                self?.refreshDomains()
            }
        }
    }

    func refreshDomains() {
        NSFileProviderManager.getDomainsWithCompletionHandler { [weak self] domains, error in
            DispatchQueue.main.async {
                if let error {
                    self?.statusMessage = error.localizedDescription
                    return
                }
                self?.installedDomains = domains.map(\.identifier.rawValue).sorted()
            }
        }
    }
}

struct HostAppView: View {
    @ObservedObject var model: HostAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Amiga File Provider")
                .font(.largeTitle.weight(.semibold))

            Text("Minimal real File Provider host app. Choose an HDF, save its security-scoped bookmark into the shared app group, then install the domain.")
                .foregroundStyle(.secondary)

            HStack {
                Button("Choose HDF…") { model.chooseImage() }
                Button("Save Bookmark") { model.saveSelection() }
                Button("Install Domain") { model.installDomain() }
                Button("Remove Domain") { model.removeDomain() }
                Button("Refresh Domains") { model.refreshDomains() }
            }

            TextField("Preferred partition", text: $model.selectedPartitionName)
                .textFieldStyle(.roundedBorder)

            if let selectedURL = model.selectedURL {
                Text(selectedURL.path)
                    .font(.caption)
                    .textSelection(.enabled)
            }

            Text(model.statusMessage)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Installed domains")
                    .font(.headline)
                ForEach(model.installedDomains, id: \.self) { identifier in
                    Text(identifier)
                        .font(.callout.monospaced())
                }
                if model.installedDomains.isEmpty {
                    Text("None")
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(24)
        .onAppear {
            model.refreshDomains()
        }
    }
}
