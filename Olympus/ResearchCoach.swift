import SwiftUI
import FoundationModels

struct ResearchLibrary: View {
    let notes:[ResearchNote]
    var body:some View { Page {
        Eyebrow(text:"Research reviewed · \(Evidence.reviewed)")
        Text("Research informs the program. Exact exercise choices, starting loads and scheduling remain individualized coaching decisions.").foregroundStyle(.secondary)
        ForEach(notes) { note in ResearchCard(note:note) }
    }.navigationTitle("Research").navigationBarTitleDisplayMode(.inline) }
}
struct ResearchCard: View {
    let note:ResearchNote
    var body:some View { Panel {
        Text(note.level.uppercased()).font(.caption2.bold()).foregroundStyle(accent)
        Text(note.title).font(.title3.bold())
        Text(note.finding)
        Text("What this doesn't prove").font(.caption.bold())
        Text(note.limitation).font(.subheadline).foregroundStyle(.secondary)
        Link(destination:note.url) { Label(note.source,systemImage:"arrow.up.right.square").font(.subheadline) }
    } }
}
