import Foundation
import Darwin

public enum NetworkInterfaceReader {
    /// Reads the exact kernel boot time using sysctl(CTL_KERN, KERN_BOOTTIME).
    public static func readBootTime() -> TimeInterval {
        var tv = timeval()
        var size = MemoryLayout<timeval>.stride
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        let status = sysctl(&mib, u_int(mib.count), &tv, &size, nil, 0)
        guard status == 0 else {
            return Date().timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime
        }
        return TimeInterval(tv.tv_sec) + (TimeInterval(tv.tv_usec) / 1_000_000.0)
    }

    /// Reads cumulative RX/TX byte counters for primary Wi-Fi (en0) and Cellular (pdp_ip*) hardware interfaces.
    public static func readTrackedInterfaces() -> [String: RawInterfaceBytes] {
        var interfaces: [String: RawInterfaceBytes] = [:]
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?

        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
            return interfaces
        }
        defer { freeifaddrs(firstAddr) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            let entry = current.pointee
            cursor = entry.ifa_next

            guard let addrPtr = entry.ifa_addr,
                  Int32(addrPtr.pointee.sa_family) == AF_LINK,
                  let namePtr = entry.ifa_name,
                  let dataPtr = entry.ifa_data else {
                continue
            }

            let name = String(cString: namePtr)
            let isPrimaryWiFi = (name == "en0")
            let isCellularWWAN = name.hasPrefix("pdp_ip")

            guard isPrimaryWiFi || isCellularWWAN else {
                continue
            }

            let networkData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
            let rx = networkData.ifi_ibytes
            let tx = networkData.ifi_obytes

            if let existing = interfaces[name] {
                interfaces[name] = RawInterfaceBytes(
                    rx: max(existing.rx, rx),
                    tx: max(existing.tx, tx)
                )
            } else {
                interfaces[name] = RawInterfaceBytes(rx: rx, tx: tx)
            }
        }

        return interfaces
    }

    public static func takeSnapshot(at date: Date = Date()) -> HardwareNetworkSnapshot {
        HardwareNetworkSnapshot(
            timestamp: date,
            bootTime: readBootTime(),
            interfaces: readTrackedInterfaces()
        )
    }
}
