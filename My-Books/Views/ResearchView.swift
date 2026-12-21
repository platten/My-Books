import SwiftUI

struct ResearchView: View {
    let lastResearchedISBN: String?
    let onReopen: (String) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if let lastResearchedISBN {
                    ContentUnavailableView {
                        Label("Last researched", systemImage: "magnifyingglass")
                    } description: {
                        Text("ISBN \(lastResearchedISBN). Scan again or reopen the last result.")
                    } actions: {
                        Button("Open last result") { onReopen(lastResearchedISBN) }
                            .buttonStyle(.glass)
                    }
                } else {
                    ContentUnavailableView("Research a book",
                        systemImage: "magnifyingglass",
                        description: Text("Tap the camera and scan a book's ISBN to see its description, ratings and subjects. Research results are never saved."))
                }
            }
            .navigationTitle("Research")
        }
    }
}
