import SwiftUI

struct SyncSettingsSheet: View {
    @ObservedObject var store: FitnessGoalStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Auto-sync changes", isOn: $store.isSyncEnabled)
                    TextField("Backend URL", text: $store.backendURLString)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Backend Sync (Optional)")
                } footer: {
                    Text("FitTrack works offline by default using local storage. Run the included Node.js backend and use http://localhost:3000 in the iOS Simulator.")
                }

                Section("Actions") {
                    Button {
                        Task { await store.testConnection() }
                    } label: {
                        Label("Test Connection", systemImage: "antenna.radiowaves.left.and.right")
                    }
                    .disabled(store.isSyncing)

                    Button {
                        Task { await store.pullFromServer() }
                    } label: {
                        Label("Pull Goals from Server", systemImage: "arrow.down.circle")
                    }
                    .disabled(store.isSyncing)

                    Button {
                        Task { await store.pushToServer() }
                    } label: {
                        Label("Push Local Goals to Server", systemImage: "arrow.up.circle")
                    }
                    .disabled(store.isSyncing)
                }

                if store.isSyncing {
                    Section {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Communicating with server...")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let status = store.syncStatusMessage {
                    Section("Status") {
                        Label(status, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }

                if let error = store.errorMessage {
                    Section("Error") {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                if let lastSyncDate = store.lastSyncDate {
                    Section {
                        HStack {
                            Text("Last Synced")
                            Spacer()
                            Text(lastSyncDate, style: .time)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Sync Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    SyncSettingsSheet(store: FitnessGoalStore())
}
