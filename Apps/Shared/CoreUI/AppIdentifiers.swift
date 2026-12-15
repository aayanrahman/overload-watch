import Foundation

/// Centralized identifiers derived from the bundle prefix so signing with a custom
/// bundle ID (including a free Apple ID) works without hardcoded team identifiers.
public enum AppIdentifiers {
    /// Reads `OVERLOAD_APP_GROUP_ID` from Info.plist if set, falling back to a default.
    public static var appGroupID: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "OVERLOAD_APP_GROUP_ID") as? String,
           !configured.isEmpty,
           !configured.contains("$(")
        {
            return configured
        }
        return "group.com.overloadapp.overload"
    }

    public static let widgetKind = "OverloadStatusComplication"
}
