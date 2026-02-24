import SwiftUI

struct AgentSettingsView: View {
    @EnvironmentObject var vm: PhoneDashboardViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                List {
                    // Connection
                    Section {
                        HStack {
                            Label("Status", systemImage: "wifi")
                            Spacer()
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(vm.connectionStatus.color)
                                    .frame(width: 8, height: 8)
                                Text(vm.connectionStatus.rawValue)
                                    .font(.system(size: 13, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Server URL")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextField("http://localhost:3141", text: $vm.serverURL)
                                .font(.system(size: 14, design: .monospaced))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("API Key")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            SecureField("API Key", text: $vm.apiKey)
                                .font(.system(size: 14, design: .monospaced))
                        }

                        Button {
                            Task { await vm.connect() }
                        } label: {
                            HStack {
                                Spacer()
                                Text(vm.isConnected ? "Reconnect" : "Connect")
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                Spacer()
                            }
                        }
                        .tint(MadronaTheme.evergreen)
                    } header: {
                        Text("Agent Connection")
                    }

                    // Agent Info
                    Section {
                        HStack {
                            PhoneAgentAvatar(size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Madrona")
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                Text("v0.1.0 — HOTL Prototype")
                                    .font(.system(size: 11, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)

                        LabeledContent("Pending") {
                            Text("\(vm.pendingRequests.count)")
                                .foregroundStyle(.orange)
                        }

                        LabeledContent("History") {
                            Text("\(vm.historyRequests.count)")
                        }
                    } header: {
                        Text("Agent")
                    }

                    // About
                    Section {
                        LabeledContent("Version", value: "0.1.0")
                        LabeledContent("Build", value: "1")
                        LabeledContent("Platform", value: "watchOS + iOS")

                        Link(destination: URL(string: "https://github.com/CryptoThaler/Madrona")!) {
                            HStack {
                                Label("GitHub", systemImage: "link")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("About Madrona")
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .tint(MadronaTheme.evergreen)
                }
            }
        }
    }
}
