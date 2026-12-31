import SwiftUI

public enum ServiceCategory: String, CaseIterable, Identifiable, Codable {
    case all = "All Processes"
    case favorites = "Favorites"
    case trackers = "Process Trackers"
    case topConsumers = "Top 10 Consumers"
    case ai = "AI & Machine Learning"
    case ide = "IDEs & Editors"
    case browser = "Web Browsers"
    case games = "Games & Gaming"
    case productivity = "Productivity & Apps"
    case web = "Frontend & Web"
    case backend = "Backend & API"
    case database = "Database & Vector"
    case container = "Containers & VMs"
    case tunnel = "Tunnels & Proxies"
    case system = "System & OS"
    case other = "Other Services"

    public var id: String { rawValue }

    /// Entries that are ways of looking at the list rather than kinds of service.
    public static let views: [ServiceCategory] = [.all, .favorites, .trackers, .topConsumers]
    public static let services = allCases.filter { !views.contains($0) }

    public var iconName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .favorites: return "star.fill"
        case .trackers: return "waveform.path.ecg"
        case .topConsumers: return "flame.fill"
        case .ai: return "brain.head.profile"
        case .ide: return "chevron.left.forwardslash.chevron.right"
        case .browser: return "safari"
        case .games: return "gamecontroller"
        case .productivity: return "macwindow"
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
        case .favorites: return .orange
        case .trackers: return CosmosTheme.accent
        case .topConsumers: return .red
        case .ai: return .pink
        case .ide: return .indigo
        case .browser: return .blue
        case .games: return .red
        case .productivity: return .purple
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
