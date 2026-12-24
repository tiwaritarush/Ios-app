import SwiftUI

enum DayloopTab: String, CaseIterable {
    case todo = "Todo"
    case tracker = "Tracker"

    var icon: String {
        switch self {
        case .todo: return "checklist"
        case .tracker: return "flame.fill"
        }
    }
}

struct RootView: View {
    @State private var selectedTab: DayloopTab = .todo

    var body: some View {
        ZStack(alignment: .bottom) {
            DayloopBackground()

            Group {
                switch selectedTab {
                case .todo:
                    TodoListView()
                case .tracker:
                    TrackerListView()
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.985)))

            liquidGlassPane
                .padding(.horizontal, 54)
                .padding(.bottom, 18)
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: selectedTab)
        .sensoryFeedback(.selection, trigger: selectedTab)
    }

    /// Floating Liquid Glass navigation pane: Todo on the left, Tracker on the right.
    private var liquidGlassPane: some View {
        GlassEffectContainer(spacing: 14) {
            HStack(spacing: 10) {
                ForEach(DayloopTab.allCases, id: \.self) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 17, weight: .bold))
                            Text(tab.rawValue)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(selectedTab == tab ? Color.white : Color.white.opacity(0.82))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        selectedTab == tab
                            ? .regular.tint(tab == .todo ? .indigo : .orange).interactive()
                            : .regular.interactive(),
                        in: .capsule
                    )
                    .accessibilityLabel(tab.rawValue)
                    .accessibilityAddTraits(selectedTab == tab ? [.isSelected] : [])
                }
            }
            .padding(7)
        }
        .shadow(color: Color.black.opacity(0.25), radius: 22, y: 10)
    }
}
