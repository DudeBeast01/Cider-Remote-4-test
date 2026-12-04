import SwiftUI

/// Landing screen: quick access to paired devices and common destinations
struct HomeView: View {
    @ObservedObject private var deviceManager: DeviceManager = .shared

    @AppStorage("refreshInterval") private var refreshInterval: Double = 10.0

    @AppStorage("homeDeviceID") private var homeDeviceID: String = ""

    /// The device Home's music comes from and plays on
    private var homeDevice: Device? {
        deviceManager.devices.first { $0.id.uuidString == homeDeviceID } ?? deviceManager.devices.first
    }

    @State private var viewingDevice: Device? = nil
    @State private var isShowingGuide: Bool = false
    /// Bumped by pull to refresh so the music rows reload too
    @State private var feedReloadToken: Int = 0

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

            if let homeDevice {
                if deviceManager.devices.count > 1 {
                    Picker("Play on", selection: Binding(
                        get: { homeDevice.id.uuidString },
                        set: { homeDeviceID = $0 }
                    )) {
                        ForEach(deviceManager.devices) { device in
                            Text(device.friendlyName).tag(device.id.uuidString)
                        }
                    }
                }

                // A new identity per device, so one PC's music never shows for another
                HomeFeedView(device: homeDevice, reloadToken: feedReloadToken) {
                    viewingDevice = homeDevice
                }
                .id(homeDevice.id)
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
            await refreshHome()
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
    private func refreshHome() async {
        feedReloadToken += 1
        for device in deviceManager.devices {
            await deviceManager.checkDeviceActivity(device)
        }
    }
}
