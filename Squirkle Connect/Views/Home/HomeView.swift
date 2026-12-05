import SwiftUI

/// Landing screen: music, library and search for the paired Cider
struct HomeView: View {
    /// Opens the app settings sheet, owned by `ContentView`
    var onSettings: () -> Void = {}
    /// Bumped when a widget asks to show the full player
    var openPlayerToken: Int = 0

    @ObservedObject private var deviceManager: DeviceManager = .shared

    @AppStorage("refreshInterval") private var refreshInterval: Double = 10.0

    @AppStorage("homeDeviceID") private var homeDeviceID: String = ""

    /// The device Home's music comes from and plays on
    private var homeDevice: Device? {
        deviceManager.devices.first { $0.id.uuidString == homeDeviceID } ?? deviceManager.devices.first
    }

    @State private var viewingDevice: Device? = nil
    /// Bumped by pull to refresh so the music rows reload too
    @State private var feedReloadToken: Int = 0
    @State private var selectedTab: HomeTab = .home

    enum HomeTab: String, Hashable {
        case library
        case home
        case search
    }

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
        Group {
            if let homeDevice {
                tabs(homeDevice)
            } else {
                emptyDevicesStack
            }
        }
        .fullScreenCover(item: $viewingDevice) { device in
            MusicPlayerView(device: device)
                .tint(Color.cider)
        }
        .onChange(of: openPlayerToken) { _, _ in
            if let homeDevice {
                viewingDevice = homeDevice
            }
        }
        // The loop stops when Home is no longer visible. Checks already running are
        // left to finish, as a cancelled request would show the device as offline.
        .task {
            while !Task.isCancelled {
                // Keep the app and the widget/Shortcut device selection in sync
                if let shared = UserDefaults.main.string(forKey: "homeDeviceID"),
                   !shared.isEmpty,
                   shared != homeDeviceID {
                    homeDeviceID = shared
                }

                for device in deviceManager.devices {
                    Task { await deviceManager.checkDeviceActivity(device) }
                }
                try? await Task.sleep(for: .seconds(max(refreshInterval, 1)))
            }
        }
        .onChange(of: homeDeviceID) { _, value in
            UserDefaults.main.set(value, forKey: "homeDeviceID")
        }
    }

    @ViewBuilder
    private func tabs(_ device: Device) -> some View {
        TabView(selection: $selectedTab) {
            Tab("Library", systemImage: "play.square.stack", value: HomeTab.library) {
                tabStack(device, title: "Library") {
                    BrowserView(device: device, embedded: true)
                }
            }

            Tab("Home", systemImage: "house", value: HomeTab.home) {
                tabStack(device, title: greeting) {
                    homeTab(device)
                }
            }

            Tab("Search", systemImage: "magnifyingglass", value: HomeTab.search) {
                tabStack(device, title: "Search") {
                    SongSearchView(device: device)
                }
            }
        }
        .tint(.blue)
        .sensoryFeedback(.selection, trigger: selectedTab)
    }

    /// Every tab owns its navigation stack so pushed screens keep the tab bar,
    /// and the mini player stays docked above it on every depth.
    @ViewBuilder
    private func tabStack<Content: View>(_ device: Device, title: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            onSettings()
                        } label: {
                            Image(systemName: "gear")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink {
                            DevicesView()
                        } label: {
                            Image(systemName: "desktopcomputer")
                        }
                    }
                }
        }
        .safeAreaInset(edge: .bottom) {
            MiniPlayerView(device: device) {
                viewingDevice = device
            }
        }
    }

    private var emptyDevicesStack: some View {
        NavigationStack {
            emptyDevices
                .navigationTitle("Home")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            onSettings()
                        } label: {
                            Image(systemName: "gear")
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private func homeTab(_ device: Device) -> some View {
        List {
            if deviceManager.devices.count > 1 {
                Picker("Play on", selection: Binding(
                    get: { device.id.uuidString },
                    set: { homeDeviceID = $0 }
                )) {
                    ForEach(deviceManager.devices) { device in
                        Text(device.friendlyName).tag(device.id.uuidString)
                    }
                }
            }

            // A new identity per device, so one PC's music never shows for another
            HomeFeedView(device: device, reloadToken: feedReloadToken) {
                viewingDevice = device
            }
            .id(device.id)
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await refreshHome()
        }
    }

    private var emptyDevices: some View {
        ContentUnavailableView {
            Label("No devices", systemImage: "desktopcomputer")
        } description: {
            Text("Pair with Cider on your computer to get started.")
        } actions: {
            NavigationLink("Manage Devices") {
                DevicesView()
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
