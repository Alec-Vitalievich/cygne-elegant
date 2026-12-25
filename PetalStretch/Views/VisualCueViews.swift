import SwiftUI
import SafariServices

@MainActor
struct StepVisualView: View {
    let step: StretchStep
    var mirrored = false
    var animate = false
    var body: some View {
        Group {
            if step.photoData != nil {
                PoseArt(pose: step.pose, photo: step.photoData)
            } else if let cue = step.cues.first(where: { $0.kind == .image }), let url = cue.url {
                RemoteCueImage(url: url, fallback: step.pose)
            } else { PoseArt(pose: step.pose, mirrored: mirrored, animate: animate) }
        }
    }
}

@MainActor
struct RemoteCueImage: View {
    let url: URL
    var fallback: Pose = .custom
    @State private var image: UIImage?
    @State private var failed = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26).fill(Petal.blush.opacity(0.6))
            if let image { Image(uiImage: image).resizable().scaledToFit().padding(8) }
            else {
                PoseArt(pose: fallback)
                VStack { Spacer();
                    if failed { Text("Online image unavailable · illustration shown").font(.caption2).padding(8).background(.regularMaterial, in: Capsule()) }
                    else { ProgressView("Loading image…").font(.caption).padding(8).background(.regularMaterial, in: Capsule()) }
                }.padding(8)
            }
        }.clipShape(RoundedRectangle(cornerRadius: 26))
            .accessibilityLabel("Online stretch reference image")
            .task(id: url) {
                image = nil; failed = false
                do {
                    let data = try await CueImageImporter.download(url)
                    try Task.checkCancellation()
                    image = UIImage(data: data)
                } catch { if !Task.isCancelled { failed = true } }
            }
    }
}

@MainActor
struct CueLinks: View {
    let cues: [VisualCue]
    let onOpen: (VisualCue) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(cues) { cue in
                Button { onOpen(cue) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: cue.kind.symbol).font(.title3).frame(width: 27)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(cue.label).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                            Text((cue.url?.host ?? "Web link") + (cue.startSeconds > 0 && cue.kind == .video && cue.url.map(WebLink.isYouTube) == true ? " · from \(clockText(cue.startSeconds))" : "")).font(.caption).foregroundStyle(Petal.muted)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").font(.caption)
                    }.foregroundStyle(Petal.rose).padding(13).background(Petal.background, in: RoundedRectangle(cornerRadius: 16))
                }.buttonStyle(.plain)
            }
        }
    }
}

@MainActor
struct CueBrowser: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let browser = SFSafariViewController(url: url)
        browser.preferredControlTintColor = UIColor(Petal.rose)
        return browser
    }
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

@MainActor
struct VisualCuePreview: View {
    let cue: VisualCue
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: SessionController
    @State private var openBrowser = false
    var body: some View {
        Group {
            if let url = cue.url {
                if cue.kind == .image {
                    NavigationStack {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 20) {
                                RemoteCueImage(url: url).frame(height: 360)
                                Text(cue.label).font(.system(.title2, design: .chosen(or: .serif))).foregroundStyle(Petal.ink)
                                Text(url.host ?? "Online image").font(.caption).foregroundStyle(Petal.muted)
                                Button("Open original image in browser") { openBrowser = true }.buttonStyle(PetalButtonStyle(secondary: true))
                            }.padding(22)
                        }.background(Petal.background).navigationTitle("Visual reference").navigationBarTitleDisplayMode(.inline)
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                            .sheet(isPresented: $openBrowser) { CueBrowser(url: url).ignoresSafeArea(edges: .bottom) }
                    }
                } else { CueBrowser(url: url).ignoresSafeArea(edges: .bottom) }
            } else { ContentUnavailableView("Link unavailable", systemImage: "link.badge.plus") }
        }.tint(Petal.rose).onAppear { if session.clock?.isRunning == true { session.pause() } }
    }
}

@MainActor
struct VisualCueEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var cue: VisualCue
    @State private var error: String?
    @FocusState private var typing: Bool
    let stretchName: String
    let onSave: (VisualCue) -> Void
    init(cue: VisualCue, stretchName: String, onSave: @escaping (VisualCue) -> Void) {
        _cue = State(initialValue: cue); self.stretchName = stretchName; self.onSave = onSave
    }
    private var searchURL: URL {
        var components = URLComponents(string: "https://www.youtube.com/results")!
        components.queryItems = [URLQueryItem(name: "search_query", value: "\(stretchName) stretch demonstration")]
        return components.url!
    }
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Your reference") {
                        Picker("Type", selection: $cue.kind) { ForEach(VisualCueKind.allCases) { Text($0.rawValue).tag($0) } }
                        TextField("Title (optional)", text: $cue.title).focused($typing)
                        TextField("Paste a web, image or YouTube link", text: $cue.address, axis: .vertical).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().focused($typing)
                    }
                    if cue.kind == .video {
                        Section {
                            HStack { Text("Start at (seconds)"); Spacer(); TextField("0", value: $cue.startSeconds, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 90).focused($typing) }
                        } footer: { Text("Optional for YouTube links. Zero keeps any timestamp already in the pasted link. Other video sites keep their original link.") }
                    }
                    Section {
                        Link(destination: searchURL) { Label("Search YouTube for this stretch", systemImage: "magnifyingglass") }
                        Text("Copy a demonstration’s Share link and paste it above. For an image, use its direct https image address rather than a search results page.").font(.footnote).foregroundStyle(Petal.muted)
                        Text("Videos and web pages open in an in-app browser when you tap them. Linked content needs internet access. Opening a reference from the session pauses the timer; resume when ready.").font(.footnote).foregroundStyle(Petal.muted)
                    }
                }.petalRows()
            }.scrollContentBackground(.hidden).background(Petal.background)
                .navigationTitle("Add a visual cue").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
                    ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Hide keyboard") { typing = false } }
                }
                .onChange(of: cue.address) { _, address in
                    if let url = WebLink.url(address) {
                        if WebLink.isYouTube(url) { cue.kind = .video }
                        else if ["jpg", "jpeg", "png", "gif", "webp", "heic", "avif"].contains(url.pathExtension.lowercased()) { cue.kind = .image }
                    }
                }
                .alert("Check the link", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
        }.tint(Petal.rose)
    }
    private func save() {
        if let validation = cue.validationError { error = validation; return }
        cue.address = WebLink.url(cue.address)?.absoluteString ?? cue.address
        cue.title = cue.title.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(cue); dismiss()
    }
}
