import SwiftUI

/// Landing screen: quick access to paired devices and common destinations
struct HomeView: View {
    @ObservedObject private var deviceManager: DeviceManager = .shared

    @AppStorage("refreshInterval") private var refreshInterval: Double = 10.0

    @State private var viewingDevice: Device? = nil
    @State private var isShowingGuide: Bool = false

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
            case 5..<12:
                return "Good morning"
            case 12..<18:
                return "Good afternoon"
            default:
                return "Good evening"
        }
    }

    var body: some View {
        List {
            // Streaming on this device is separate from the Cider remote below
            Section {
                NavigationLink {
                    PhoneStreamingView()
                } label: {
                    Label("Stream on this \(UIDevice.current.localizedModel)", systemImage: "play.circle.fill")
                }
            }

            Section {
                if deviceManager.devices.isEmpty {
                    Text("No devices yet. Open Manage Devices to pair with Cider.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(deviceManager.devices) { device in
                        Button {
                            viewingDevice = device
                        } label: {
                            DeviceRowView(device: device)
                        }
                        .tint(Color.primary)
                    }
                }
            } header: {
                Text("Your devices")
            }

            Section {
                NavigationLink {
                    DevicesView()
                } label: {
                    Label("Manage Devices", systemImage: "desktopcomputer")
                }

                Button {
                    isShowingGuide = true
                } label: {
                    Label("Connection Guide", systemImage: "book.and.wrench")
                }
                .tint(Color.primary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(greeting)
        .navigationDestination(item: $viewingDevice) { device in
            MusicPlayerView(device: device)
                .tint(Color.cider)
        }
        .sheet(isPresented: $isShowingGuide) {
            ConnectionGuideView()
        }
        .refreshable {
            await refreshDevices()
        }
        // The loop stops when Home is no longer visible. Checks already running are
        // left to finish, as a cancelled request would show the device as offline.
        .task {
            while !Task.isCancelled {
                for device in deviceManager.devices {
                    Task { await deviceManager.checkDeviceActivity(device) }
                }
                try? await Task.sleep(for: .seconds(max(refreshInterval, 1)))
            }
        }
    }

    @MainActor
    private func refreshDevices() async {
        for device in deviceManager.devices {
            await deviceManager.checkDeviceActivity(device)
        }
    }
}
