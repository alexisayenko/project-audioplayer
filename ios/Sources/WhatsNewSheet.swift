import SwiftUI

/// The bundled release list, written by scripts/gen-whats-new.py from the same sources as the web Features page.
struct WhatsNew: Decodable {
    struct Release: Decodable, Identifiable {
        let build: String?
        let date: String?
        let notes: [String]
        var id: String { build ?? "next" }

        /// A release with no recorded build is the running one on TestFlight and not yet released anywhere else.
        func title(running: String, onTestFlight: Bool) -> String {
            if let build { return [build, date].compactMap { $0 }.joined(separator: " \u{00B7} ") }
            return onTestFlight ? "\(running) \u{00B7} This build" : "Coming \u{00B7} not in a released build"
        }
    }

    let releases: [Release]

    static func load(from bundle: Bundle = .main) -> WhatsNew {
        guard let url = bundle.url(forResource: "whats-new", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode(WhatsNew.self, from: data) else { return WhatsNew(releases: []) }
        return list
    }
}

struct WhatsNewSheet: View {
    let onTestFlight: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var releases = WhatsNew.load().releases

    private var running: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: DS.Space.space3) {
                    if releases.isEmpty { Text("No releases yet.").dsCaption() }
                    ForEach(releases) { release in
                        VStack(alignment: .leading, spacing: DS.Space.space2) {
                            SectionLabel(release.title(running: running, onTestFlight: onTestFlight))
                            VStack(alignment: .leading, spacing: DS.Space.space2) {
                                ForEach(release.notes, id: \.self) { note in
                                    Text(note).font(T.subhead).foregroundStyle(DS.Color.ink)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(DS.Space.space4)
                            .dsSlab()
                        }
                    }
                }
                .padding(DS.Space.space4)
            }
            .dsGround()
            .navigationTitle("What's New").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.foregroundStyle(DS.Color.accentInk) }
            }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(DS.Radius.radiusTray).presentationBackground(DS.Color.ground)
    }
}
