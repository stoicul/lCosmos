import SwiftUI

public struct CategoryFilterBar: View {
    @ObservedObject var appState: AppState

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ServiceCategory.allCases) { category in
                    let isSelected = appState.selectedCategory == category
                    let count = category == .all
                        ? appState.filteredProcesses.count
                        : appState.processes.filter { $0.category == category && (!appState.hideSystemProcesses || !$0.isSystemDaemon) }.count

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            appState.selectedCategory = category
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: category.iconName)
                                .font(.system(size: 11))
                            Text(category.rawValue)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                            if count > 0 {
                                Text("\(count)")
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(isSelected ? Color.white.opacity(0.25) : Color.primary.opacity(0.08))
                                    .cornerRadius(10)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(isSelected ? category.color.opacity(0.85) : Color.primary.opacity(0.05))
                        .foregroundColor(isSelected ? .white : .primary)
                        .cornerRadius(14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
    }
}
