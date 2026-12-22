import SwiftUI

enum RootTab: Hashable, CaseIterable {
    case owned
    case interested
    case research

    var title: String {
        switch self {
        case .owned: return "Owned"
        case .interested: return "Interested in"
        case .research: return "Research"
        }
    }

    var symbol: String {
        switch self {
        case .owned: return "books.vertical"
        case .interested: return "bookmark"
        case .research: return "magnifyingglass"
        }
    }

    var libraryStatus: LibraryStatus? {
        switch self {
        case .owned: return .owned
        case .interested: return .interested
        case .research: return nil
        }
    }
}

struct RootTabView: View {
    @State private var selectedTab: RootTab = .owned
    @State private var showScanner = false
    @State private var reopen: ResearchedISBN?
    @State private var lastResearchedISBN: String?

    var body: some View {
        ZStack(alignment: .bottom) {
            // The system TabView's selection binding did not reliably
            // write back in this iOS 27 setup (the scanner always
            // opened for Owned), so the tab is driven by plain @State.
            switch selectedTab {
            case .owned:
                BookListView(status: .owned)
            case .interested:
                BookListView(status: .interested)
            case .research:
                ResearchView(
                    lastResearchedISBN: lastResearchedISBN,
                    onReopen: { reopen = ResearchedISBN(value: $0) }
                )
            }

            Button {
                showScanner = true
            } label: {
                Image(systemName: "camera.viewfinder")
                    .font(.title2)
                    .frame(width: 62, height: 62)
            }
            .buttonStyle(.glassProminent)
            .padding(.bottom, 92)
            .accessibilityLabel("Scan a book")

            tabBar
                .padding(.bottom, 10)
                .padding(.horizontal, 16)
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScannerFullScreenView(
                targetName: selectedTab.title,
                status: selectedTab.libraryStatus,
                onResearched: { lastResearchedISBN = $0 }
            )
        }
        // Reopening the last research result does not go through the scanner,
        // so a plain sheet is safe here.
        .sheet(item: $reopen) { item in
            ResearchDetailView(isbn: item.value)
        }
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(RootTab.allCases, id: \.self) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: tab.symbol)
                        Text(tab.title)
                            .font(.caption)
                    }
                    .foregroundStyle(selectedTab == tab ? Color.accentColor : .primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(selectedTab == tab ? Color.secondary.opacity(0.15) : Color.clear)
                    )
                }
            }
        }
        .padding(6)
        .glassEffect()
    }
}

private struct ResearchedISBN: Identifiable {
    let value: String
    var id: String { value }
}
