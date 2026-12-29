import DesignSystem
import L10n
import SharedUI
import SwiftUI
import VoyagerEnv
import VoyagerModel

private enum SidebarItem: Hashable {
    case tab(AppTab)
    case mode(ExploreMode)
}

/// Regular width: a sidebar with the four tabs and the Explore modes as sub-rows, the tab's root in the content
/// column and the pushed screens in the detail column.
struct SidebarShell: View {
    let env: AppEnvironment
    let router: AppRouter
    let unread: UnreadBadge
    let consent: ConsentState
    @State private var visibility = NavigationSplitViewVisibility.all
    @State private var isPortrait = false

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            List(selection: selection) {
                row(.tab(.trips))
                row(.tab(.explore))
                ForEach(ExploreMode.allCases, id: \.self) { mode in
                    row(.mode(mode)).padding(.leading, Spacing.lg)
                }
                row(.tab(.alerts))
                row(.tab(.you))
            }
            .navigationTitle(Text(verbatim: "Argonaut"))
            .accessibilityIdentifier("shell.sidebar")
        } content: {
            TabRoot(env: env, router: router, tab: router.selectedTab, showsModePicker: false)
        } detail: {
            detail
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { isPortrait = proxy.size.width < proxy.size.height }
                    .onChange(of: proxy.size) { _, size in isPortrait = size.width < size.height }
            }
        )
        .onChange(of: router.path(router.selectedTab).isEmpty) { _, isEmpty in
            // A pushed screen opens in the detail column; in portrait the content column would stay on top of it as a
            // dimming overlay that swallows the first tap (the iPad smoke flows tapped the dismiss region, not the field).
            if isPortrait { visibility = isEmpty ? .doubleColumn : .detailOnly }
        }
        .safeAreaInset(edge: .bottom) { ConsentCard(telemetry: env.telemetry, state: consent) }
    }

    /// A portrait iPad fits two of the three columns. Choosing a row there used to leave only the (empty) detail column
    /// on screen, so the tab's screen in the content column, and with it every link to a detail, was out of reach (found
    /// by the iPad UI smoke flows). Showing content + detail keeps the chosen screen visible; the toggle brings the
    /// sidebar back. Landscape has room for all three and is left alone.
    private func showContentColumn() {
        if isPortrait { visibility = .doubleColumn }
    }

    private var selection: Binding<SidebarItem?> {
        mainBinding(
            get: { router.selectedTab == .explore ? .mode(router.exploreMode) : .tab(router.selectedTab) },
            set: { item in
                switch item {
                case .tab(let tab): router.open(.tab(tab))
                case .mode(let mode): router.open(.explore(mode))
                case nil: break
                }
                showContentColumn()
            })
    }

    @ViewBuilder private func row(_ item: SidebarItem) -> some View {
        switch item {
        case .tab(let tab):
            Label(TabInfo.title(tab), systemImage: TabInfo.icon(tab))
                .badge(tab == .alerts ? unread.count : 0)
                .tag(item)
                .hoverEffectIfAvailable()
        case .mode(let mode):
            Label(TabInfo.modeTitle(mode), systemImage: TabInfo.modeIcon(mode))
                .tag(item)
                .hoverEffectIfAvailable()
        }
    }

    /// The first pushed route is the detail root; later pushes stack on it.
    private var detail: some View {
        let tab = router.selectedTab
        let path = router.path(tab)
        return NavigationStack(path: detailPath(tab)) {
            Group {
                if let first = path.first {
                    RouteDestination(env: env, router: router, route: first)
                } else {
                    EmptyState(icon: TabInfo.icon(tab), title: TabInfo.title(tab))
                }
            }
            .id(path.first)
            .navigationDestination(for: Route.self) { route in
                RouteDestination(env: env, router: router, route: route)
            }
        }
    }

    private func detailPath(_ tab: AppTab) -> Binding<[Route]> {
        mainBinding(
            get: { Array(router.path(tab).dropFirst()) },
            set: { router.paths[tab] = Array(router.path(tab).prefix(1)) + $0 })
    }
}
