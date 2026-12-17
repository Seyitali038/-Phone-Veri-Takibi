import Foundation

public enum ByteFormatterHelper {
    private static let trLocale = Locale(identifier: "tr_TR")

    private static let kb: Double = 1_024.0
    private static let mb: Double = 1_048_576.0
    private static let gb: Double = 1_073_741_824.0
    private static let tb: Double = 1_099_511_627_776.0

    /// Formats byte count cleanly in Turkish (e.g. "Sıfır KB", "59 KB", "18,4 MB", "4,25 GB").
    public static func formatBytes(_ bytes: UInt64, zeroText: String = "Sıfır KB") -> String {
        if bytes == 0 {
            return zeroText
        }

        let value = Double(bytes)
        if value < kb {
            return "1 KB"
        } else if value < mb {
            let amount = value / kb
            return "\(formatNumber(amount, maxDecimals: 0)) KB"
        } else if value < gb {
            let amount = value / mb
            let decimals = amount >= 100 ? 0 : 1
            return "\(formatNumber(amount, maxDecimals: decimals)) MB"
        } else if value < tb {
            let amount = value / gb
            let decimals = amount >= 100 ? 1 : 2
            return "\(formatNumber(amount, maxDecimals: decimals)) GB"
        } else {
            let amount = value / tb
            return "\(formatNumber(amount, maxDecimals: 2)) TB"
        }
    }

    /// Formats speed in bytes/sec (e.g. "Sıfır KB/s", "420 KB/s", "12,4 MB/s").
    public static func formatSpeed(_ bytesPerSecond: Double, zeroText: String = "Sıfır KB/s") -> String {
        if bytesPerSecond < 256 {
            return zeroText
        }

        if bytesPerSecond < mb {
            let amount = max(1, bytesPerSecond / kb)
            let decimals = amount >= 100 ? 0 : (amount >= 10 ? 0 : 1)
            return "\(formatNumber(amount, maxDecimals: decimals)) KB/s"
        } else if bytesPerSecond < gb {
            let amount = bytesPerSecond / mb
            let decimals = amount >= 100 ? 1 : 2
            return "\(formatNumber(amount, maxDecimals: decimals)) MB/s"
        } else {
            let amount = bytesPerSecond / gb
            return "\(formatNumber(amount, maxDecimals: 2)) GB/s"
        }
    }

    /// Converts bytes to megabytes or gigabytes for chart scaling.
    public static func bestChartUnit(forMaxBytes maxBytes: UInt64) -> (unitLabel: String, divisor: Double) {
        if maxBytes >= UInt64(gb) {
            return ("GB", gb)
        } else if maxBytes >= UInt64(mb) {
            return ("MB", mb)
        } else {
            return ("KB", kb)
        }
    }

    public static func formatNumber(_ value: Double, minDecimals: Int = 0, maxDecimals: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.locale = trLocale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = minDecimals
        formatter.maximumFractionDigits = maxDecimals
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(maxDecimals)f", value)
    }

    public static func formatGB(_ gbValue: Double) -> String {
        if gbValue >= 1024 {
            return "\(formatNumber(gbValue / 1024.0, maxDecimals: 2)) TB"
        }
        let decimals = gbValue.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1
        return "\(formatNumber(gbValue, maxDecimals: decimals)) GB"
    }
}
