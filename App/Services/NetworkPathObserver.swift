import Foundation
import Network

public enum ActiveConnectionKind: String, Equatable, Sendable {
    case wifi
    case cellular
    case other
    case offline

    public var label: String {
        switch self {
        case .wifi:
            return "Wi-Fi Bağlı"
        case .cellular:
            return "Hücresel Bağlı"
        case .other:
            return "Ağ Bağlı"
        case .offline:
            return "Çevrimdışı"
        }
    }

    public var systemImage: String {
        switch self {
        case .wifi:
            return "wifi"
        case .cellular:
            return "antenna.radiowaves.left.and.right"
        case .other:
            return "network"
        case .offline:
            return "wifi.slash"
        }
    }
}

public final class NetworkPathObserver {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.seyitali.veritakip.pathmonitor", qos: .utility)
    public var onChange: ((ActiveConnectionKind) -> Void)?

    public init() {}

    public func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let kind: ActiveConnectionKind
            if path.status != .satisfied {
                kind = .offline
            } else if path.usesInterfaceType(.wifi) {
                kind = .wifi
            } else if path.usesInterfaceType(.cellular) {
                kind = .cellular
            } else {
                kind = .other
            }
            DispatchQueue.main.async {
                self?.onChange?(kind)
            }
        }
        monitor.start(queue: queue)
    }

    public func stop() {
        monitor.cancel()
    }
}
