import SwiftUI

enum RootTab: Hashable {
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
}

struct RootTabView: View {
    @State private var selectedTab: RootTab = .owned
    @State private var showScanner = false
    @State private var reopen: ResearchedISBN?
    @State private var lastResearchedISBN: String?

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                Tab("Owned", systemImage: "books.vertical", value: .owned) {
                    BookListView(status: .owned)
                }
                Tab("Interested in", systemImage: "bookmark", value: .interested) {
                    BookListView(status: .interested)
                }
                Tab("Research", systemImage: "magnifyingglass", value: .research) {
                    ResearchView(
                        lastResearchedISBN: lastResearchedISBN,
                        onReopen: { reopen = ResearchedISBN(value: $0) }
                    )
                }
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
}

private struct ResearchedISBN: Identifiable {
    let value: String
    var id: String { value }
}

private extension RootTab {
    var libraryStatus: LibraryStatus? {
        switch self {
        case .owned: return .owned
        case .interested: return .interested
        case .research: return nil
        }
    }
}

