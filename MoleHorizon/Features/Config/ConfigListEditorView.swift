import AppKit
import SwiftUI

private struct ConfigEntryItem: Identifiable, Equatable {
    let id: String
    let value: String
}

/// Interactive editor synced directly with Mole CLI config files (`whitelist`, `whitelist_optimize`, `purge_paths`).
public struct ConfigListEditorView: View {
    let kind: MoleConfigStore.ConfigKind
    let title: String
    let subtitle: String
    let placeholder: String
    let store: MoleConfigStore

    @State private var entries: [String] = []
    @State private var newEntryText: String = ""
    @State private var statusNote: String?
    @State private var errorMessage: String?

    public init(
        kind: MoleConfigStore.ConfigKind,
        title: String,
        subtitle: String,
        placeholder: String = "/path/to/protect",
        store: MoleConfigStore = MoleConfigStore()
    ) {
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.placeholder = placeholder
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)
                    Text(store.fileURL(for: kind).path)
                        .font(HorizonTheme.monoLabel(11))
                        .foregroundStyle(HorizonTheme.monoMuted)
                }

                Spacer()

                if let statusNote {
                    Text(statusNote)
                        .font(HorizonTheme.monoLabel(11, weight: .semibold))
                        .foregroundStyle(HorizonTheme.okGreen)
                }
            }

            Text(subtitle)
                .font(HorizonTheme.monoLabel(12))
                .foregroundStyle(HorizonTheme.textSecondary)

            HStack(spacing: 8) {
                TextField(placeholder, text: $newEntryText)
                    .textFieldStyle(.plain)
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(HorizonTheme.deepNight.opacity(0.75))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )
                    .onSubmit {
                        addEntry(newEntryText)
                    }

                HorizonActionButton(String(localized: "Browse..."), systemImage: "folder", tone: .secondary) {
                    pickFolder()
                }

                HorizonActionButton(
                    String(localized: "Add"),
                    systemImage: "plus",
                    tone: .primary,
                    isDisabled: newEntryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    addEntry(newEntryText)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            ScrollView {
                if entries.isEmpty {
                    Text(String(localized: "No custom entries configured yet."))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.monoMuted)
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    let rowItems = entries.map { ConfigEntryItem(id: $0, value: $0) }
                    VStack(spacing: 0) {
                        ForEach(Array(rowItems.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 10) {
                                Text(item.value)
                                    .font(HorizonTheme.monoLabel(12))
                                    .foregroundStyle(HorizonTheme.textPrimary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer()
                                Button {
                                    removeEntry(item.value)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundStyle(HorizonTheme.alertCoral)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 7)
                            if idx < rowItems.count - 1 {
                                Rectangle().fill(HorizonTheme.hairline).frame(height: 1)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(HorizonTheme.deepNight.opacity(0.55))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task(id: kind.rawValue) {
            reload()
        }
    }

    private func reload() {
        errorMessage = nil
        do {
            entries = try store.loadEntries(kind: kind)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func addEntry(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !entries.contains(trimmed) {
            entries.append(trimmed)
        }
        newEntryText = ""
        persist()
    }

    private func removeEntry(_ target: String) {
        entries.removeAll { $0 == target }
        persist()
    }

    private func persist() {
        errorMessage = nil
        do {
            try store.saveEntries(entries, kind: kind)
            statusNote = String(localized: "Saved")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = (kind != .purgePaths)
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            addEntry(url.path)
        }
    }
}
