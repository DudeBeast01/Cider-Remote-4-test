import SwiftUI

/// Landing screen: music, library and search for the paired Cider
struct HomeView: View {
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

    private var navigationTitleText: String {
        switch selectedTab {
            case .home:
                return greeting
            case .library:
                return "Library"
            case .search:
                return "Search"
        }
    }

    var body: some View {
        Group {
            if let homeDevice {
                tabs(homeDevice)
            } else {
                emptyDevices
            }
        }
        .navigationTitle(navigationTitleText)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    DevicesView()
                } label: {
                    Image(systemName: "desktopcomputer")
                }
            }
        }
        .navigationDestination(item: $viewingDevice) { device in
            MusicPlayerView(device: device)
                .tint(Color.cider)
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

    @ViewBuilder
    private func tabs(_ device: Device) -> some View {
        TabView(selection: $selectedTab) {
            Tab("Library", systemImage: "play.square.stack", value: HomeTab.library) {
                tabContent(device) {
                    BrowserView(device: device, embedded: true)
                }
            }

            Tab("Home", systemImage: "house", value: HomeTab.home) {
                tabContent(device) {
                    homeTab(device)
                }
            }

            Tab("Search", systemImage: "magnifyingglass", value: HomeTab.search) {
                tabContent(device) {
                    SongSearchView(device: device)
                }
            }
        }
        .tint(.blue)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .modifier(TabBarMiniPlayer(device: device) {
            viewingDevice = device
        })
    }

    /// The mini player rides in the tab bar accessory on iOS 26, and above the
    /// tab bar as a safe area inset on earlier versions.
    @ViewBuilder
    private func tabContent<Content: View>(_ device: Device, @ViewBuilder content: () -> Content) -> some View {
        if #available(iOS 26.0, *) {
            content()
        } else {
            content()
                .safeAreaInset(edge: .bottom) {
                    MiniPlayerView(device: device) {
                        viewingDevice = device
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

/// Puts the mini player in the tab bar accessory on iOS 26
private struct TabBarMiniPlayer: ViewModifier {
    let device: Device
    let onOpen: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .tabViewBottomAccessory {
                    MiniPlayerView(device: device, onOpen: onOpen)
                }
        } else {
            content
        }
    }
}
