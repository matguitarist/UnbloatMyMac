import Foundation

/// The configuration profile that switches Apple Intelligence features off.
public enum Profile {
    public static func data(restrictions: Set<String>) throws -> Data {
        var payload: [String: Any] = [
            "PayloadType": "com.apple.applicationaccess",
            "PayloadIdentifier": "\(Catalog.profileIdentifier).restrictions",
            "PayloadUUID": "6E1F4A52-3B7C-4D2E-9A51-A1B2C3D4E5F6",
            "PayloadVersion": 1,
            "PayloadDisplayName": "Apple Intelligence Restrictions",
        ]
        for key in restrictions.sorted() { payload[key] = false }
        let profile: [String: Any] = [
            "PayloadContent": [payload],
            "PayloadDisplayName": "UnbloatMyMac: Apple Intelligence",
            "PayloadDescription": "Turns off the Apple Intelligence features you chose in UnbloatMyMac. Remove it to turn them back on.",
            "PayloadIdentifier": Catalog.profileIdentifier,
            "PayloadOrganization": "UnbloatMyMac",
            "PayloadType": "Configuration",
            "PayloadUUID": "0B8E2C6D-7F14-4A9B-8C3E-5D2A1F0E9B47",
            "PayloadVersion": 1,
            "PayloadScope": "System",
            "PayloadRemovalDisallowed": false,
        ]
        return try PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
    }
}
