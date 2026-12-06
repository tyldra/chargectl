import Foundation

/// Reads the charge limit macOS itself enforces (System Settings › Battery › Charging).
/// powerd keeps the active policies for the current boot in a world-readable file.
nonisolated enum NativeChargeLimit {
    static let preferencesURL = URL(fileURLWithPath: "/Library/Preferences/com.apple.powerd.charging.plist")

    /// The limit macOS enforces and how.
    struct Policy: Equatable, Sendable {
        var limit: Int
        /// Above the limit, macOS runs the Mac on battery down to it instead of only not charging.
        var drains: Bool
    }

    /// The lowest active macOS limit this boot, or nil when macOS is not limiting. powerd writes
    /// the file once a limit is set, so a missing one means no limit.
    static func current() -> Policy? {
        guard let data = try? Data(contentsOf: preferencesURL) else { return nil }
        return policy(inPreferences: data, bootSession: bootSessionUUID())
    }

    /// The active policy in powerd's preferences, or nil when there is none or it is from an
    /// earlier boot, when it is no longer in force.
    static func policy(inPreferences data: Data, bootSession: String?) -> Policy? {
        guard
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let policies = plist["policies"] as? Data
        else { return nil }
        if let stored = plist["bootSessionUUID"] as? String, let bootSession, stored != bootSession {
            return nil
        }
        return activePolicy(inArchive: policies)
    }

    static func activePolicy(inArchive data: Data) -> Policy? {
        guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        unarchiver.setClass(PowerdChargePolicy.self, forClassName: "ChargeCtrlPolicy")
        let root = unarchiver.decodeObject(
            of: [NSArray.self, PowerdChargePolicy.self], forKey: NSKeyedArchiveRootObjectKey)
        unarchiver.finishDecoding()
        let policies = (root as? [Any] ?? []).compactMap { $0 as? PowerdChargePolicy }
        return activePolicy(policies).map { Policy(limit: $0.socLimit, drains: $0.drain) }
    }

    private static func activePolicy(_ policies: [PowerdChargePolicy]) -> PowerdChargePolicy? {
        policies.filter { !$0.terminated && (1..<100).contains($0.socLimit) }.min { $0.socLimit < $1.socLimit }
    }

    static func bootSessionUUID() -> String? {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}

/// The fields this app reads from powerd's private ChargeCtrlPolicy archive.
@objc(ChargectlPowerdChargePolicy)
nonisolated final class PowerdChargePolicy: NSObject, NSSecureCoding {
    static var supportsSecureCoding: Bool { true }

    let socLimit: Int
    let terminated: Bool
    /// Above the limit, macOS runs the Mac on battery down to it instead of only not charging.
    let drain: Bool

    init(socLimit: Int, terminated: Bool, drain: Bool) {
        self.socLimit = socLimit
        self.terminated = terminated
        self.drain = drain
    }

    init?(coder: NSCoder) {
        socLimit = coder.decodeInteger(forKey: "soclimit")
        terminated = coder.decodeBool(forKey: "terminated")
        drain = coder.decodeBool(forKey: "drain")
    }

    func encode(with coder: NSCoder) {
        coder.encode(socLimit, forKey: "soclimit")
        coder.encode(terminated, forKey: "terminated")
        coder.encode(drain, forKey: "drain")
    }
}
