// Made by Lumaa

import Foundation
import AppIntents

struct DeviceEntity: Identifiable, Codable, AppEntity {
    let id: UUID
    let name: String
    let token: String
    let host: String
    let connectionMethod: String
    var isActive: Bool
    var isPlaying: Bool

    init(
        id: UUID = UUID(),
        name: String,
        token: String,
        host: String,
        connectionMethod: String = "lan",
        isActive: Bool = false,
        isPlaying: Bool = false
    ) {
        self.id = id
        self.name = name
        self.token = token
        self.host = host
        self.connectionMethod = connectionMethod
        self.isActive = isActive
        self.isPlaying = isPlaying
    }

    init(from device: Device) {
        self.id = device.id
        self.name = device.friendlyName
        self.token = device.token
        self.host = device.host
		self.connectionMethod = device.connectionMethod.rawValue
        self.isActive = device.isActive
        self.isPlaying = false
    }

    static var defaultQuery: DeviceQuery = .init()

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Device"
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(stringLiteral: self.name)
    }

    /// Same rule as the main app: Cider 4.x and newer speak the v2 API. The
    /// shared `Device` struct does not carry the version, so read it from the
    /// raw saved JSON instead.
    var useV2: Bool {
        guard let data = UserDefaults.main.data(forKey: "savedDevices"),
              let entries = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let entry = entries.first(where: { ($0["id"] as? String)?.caseInsensitiveCompare(id.uuidString) == .orderedSame }),
              let version = entry["version"] as? String,
              let major = Int(version.split(separator: ".").first ?? "") else {
            return false
        }
        return major >= 4
    }

    /// v2 wraps its payload in "data"; v1 returns the bare object. Both are
    /// unwrapped here so callers get the inner dictionary either way.
    func sendRequest(endpoint: String, method: String = "GET", body: [String: Any]? = nil, version: String? = nil) async -> (statusCode: Int, response: Any) {
        let v = version ?? (useV2 ? "v2" : "v1")
        let baseURL = self.connectionMethod == "tunnel"
        ? "https://\(self.host)"
        : "http://\(self.host):10767"
        guard let url = URL(string: "\(baseURL)/api/\(v)/\(endpoint)") else {
            return (statusCode: -1, response: -1)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.addValue(self.token, forHTTPHeaderField: "apptoken")
        request.timeoutInterval = 3.0

        if let body = body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
            request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        if let (data, response) = try? await URLSession.shared.data(for: request) {
            guard let httpResponse = response as? HTTPURLResponse else {
                return (statusCode: -1, response: -1)
            }

            do {
                let json = try JSONSerialization.jsonObject(with: data, options: [])
                if v == "v2", let jsonDict = json as? [String: Any], let inner = jsonDict["data"] {
                    return (statusCode: httpResponse.statusCode, response: inner)
                }
                return (statusCode: httpResponse.statusCode, response: json)
            } catch {
                return (statusCode: -1, response: error)
            }
        } else {
            return (statusCode: -1, response: -1)
        }
    }
}

struct DeviceQuery: EntityQuery {
    init() {}

    func loadDevices() -> [DeviceEntity] {
        guard let savedDevicesData: Data = UserDefaults.main.data(forKey: "savedDevices") else { return [] }

        do {
            let decoder = JSONDecoder()
            let decodedDevices = try decoder.decode([Device].self, from: savedDevicesData)
            return decodedDevices.map { DeviceEntity(from: $0) }
        } catch {
            print("Error decoding saved devices: \(error)")
            return []
        }
    }

    func entities(for identifiers: [DeviceEntity.ID]) async throws -> [DeviceEntity] {
        let devices: [DeviceEntity] = self.loadDevices().filter { identifiers.contains($0.id) }
        return devices
    }

    func suggestedEntities() async throws -> [DeviceEntity] {
        return self.loadDevices()
    }

    func defaultResult() async -> DeviceEntity? {
        let firstActive: DeviceEntity? = self.loadDevices().filter { $0.isActive }.first
        return firstActive
    }
}
