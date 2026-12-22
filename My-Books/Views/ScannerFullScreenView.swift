import SwiftUI

struct ScannerFullScreenView: View {
    let targetName: String
    /// Non-nil on Owned / Interested in; nil on Research (shows the detail view).
    let status: LibraryStatus?
    let onResearched: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scannedISBN: String?
    @State private var permissionDenied = false

    /// Shown only when UI tests launch the app with the flag set, so
    /// Release builds used for screenshots never show it.
    static var simulationEnabled: Bool {
        ProcessInfo.processInfo.environment["MYBOOKS_SIMULATE_SCAN"] == "1"
    }

    var body: some View {
        Group {
            if let scannedISBN {
                // Lookup happens inside the same full-screen cover, so there
                // is no cover-dismiss → sheet-present handoff to lose.
                if let status {
                    ScanDestinationView(isbn: scannedISBN, status: status)
                } else {
                    ResearchDetailView(isbn: scannedISBN)
                }
            } else {
                cameraUI
            }
        }
        .navigationBarHidden(true)
    }

    private var cameraUI: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if permissionDenied {
                VStack {
                    ContentUnavailableView("Camera unavailable",
                        systemImage: "camera.slash",
                        description: Text("Allow camera access in Settings to scan book barcodes."))
                        .background(Color.black.opacity(0.7))
                    HStack(spacing: 16) {
                        Button("Cancel") { dismiss() }
                            .buttonStyle(.glass)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.glassProminent)
                    }
                    .padding(.bottom, 48)
                }
            } else {
                BarcodeScannerView(
                    onScan: { isbn in
                        if status == nil { onResearched(isbn) }
                        scannedISBN = isbn
                    },
                    onPermissionDenied: { permissionDenied = true }
                )
                VStack {
                    Spacer()
                    Text("Point at the ISBN barcode")
                        .foregroundStyle(.white)
                        .padding(.bottom, 8)
                    Text(targetName == "Research" ? "Researching this book" : "Adding to \(targetName)")
                        .foregroundStyle(.white.opacity(0.75))
                        .font(.subheadline)
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(.glass)
                        .padding(.bottom, 36)
                }
                if Self.simulationEnabled {
                    VStack {
                        Spacer()
                        Button("Simulate scan (debug)") {
                            if status == nil { onResearched("9780062670533") }
                            scannedISBN = "9780062670533"
                        }
                        .buttonStyle(.glass)
                        .padding(.bottom, 110)
                    }
                }
            }
        }
    }
}
