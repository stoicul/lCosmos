import SwiftUI

public enum ServiceCategory: String, CaseIterable, Identifiable, Codable {
    case all = "All"
    case trackers = "Process Trackers"
    case topConsumers = "Top 10 Consumers"
    case ai = "AI & Machine Learning"
    case web = "Frontend & Web"
    case backend = "Backend & API"
    case database = "Database & Vector"
    case container = "Containers & VMs"
    case tunnel = "Tunnels & Proxies"
    case system = "System & OS"
    case other = "Other Services"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .trackers: return "waveform.path.ecg"
        case .topConsumers: return "flame.fill"
        case .ai: return "brain.head.profile"
        case .web: return "globe"
        case .backend: return "server.rack"
        case .database: return "cylinder.split.1x2"
        case .container: return "shippingbox"
        case .tunnel: return "network"
        case .system: return "gearshape.2"
        case .other: return "ellipsis.circle"
        }
    }

    public var color: Color {
        switch self {
        case .all: return .primary
        case .trackers: return Color(red: 0.14, green: 0.39, blue: 0.92) // Royal Blue
        case .topConsumers: return .red
        case .ai: return .pink
        case .web: return .cyan
        case .backend: return .green
        case .database: return .purple
        case .container: return .blue
        case .tunnel: return .orange
        case .system: return .gray
        case .other: return .indigo
        }
    }
}
