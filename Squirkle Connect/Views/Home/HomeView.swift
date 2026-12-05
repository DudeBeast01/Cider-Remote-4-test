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

    @Namespace private var tabSelection

    enum HomeTab: String, CaseIterable, Identifiable {
        case library
        case home
        case search

        var id: String { rawValue }

        var title: String {
            switch self {
                case .library:
                    return "Library"
                case .home:
                    return "Home"
                case .search:
                    return "Search"
            }
        }

        var symbol: String {
            switch self {
                case .library:
                    return "play.square.stack"
                case .home:
                    return "house"
                case .search:
                    return "magnifyingglass"
            }
        }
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
                switch selectedTab {
                    case .home:
                        homeTab(homeDevice)
                    case .library:
                        BrowserView(device: homeDevice, embedded: true)
                    case .search:
                        SongSearchView(device: homeDevice)
                }
            } else {
                emptyDevices
            }
        }
        .safeAreaInset(edge: .bottom) {
            if homeDevice != nil {
                tabBar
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

    /// Liquid Glass tab bar with a sliding selection
    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(HomeTab.allCases) { tab in
                Button {
                    withAnimation(.spring(duration: 0.3)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 17, weight: .semibold))
                        Text(tab.title)
                            .font(.caption2.bold())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if selectedTab == tab {
                            Capsule()
                                .fill(Color.cider.opacity(0.25))
                                .matchedGeometryEffect(id: "selectedTab", in: tabSelection)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(selectedTab == tab ? Color.cider : Color.secondary)
            }
        }
        .padding(6)
        .modifier(GlassBar())
        .padding(.horizontal)
        .padding(.bottom, 2)
    }

    @MainActor
    private func refreshHome() async {
        feedReloadToken += 1
        for device in deviceManager.devices {
            await deviceManager.checkDeviceActivity(device)
        }
    }
}

/// Liquid Glass capsule on iOS 26, thin material before that
private struct GlassBar: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: Capsule())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
        }
    }
}
