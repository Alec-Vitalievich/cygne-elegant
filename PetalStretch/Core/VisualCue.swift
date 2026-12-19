import Foundation

enum VisualCueKind: String, Codable, CaseIterable, Identifiable {
    case image = "Image", video = "Video / YouTube", webpage = "Web page"
    var id: String { rawValue }
    var symbol: String {
        switch self { case .image: return "photo"; case .video: return "play.rectangle"; case .webpage: return "safari" }
    }
}

enum WebLink {
    static func url(_ text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 2048, !trimmed.contains(where: { $0.isNewline }) else { return nil }
        let value: String
        if let scheme = URLComponents(string: trimmed)?.scheme {
            guard ["http", "https"].contains(scheme.lowercased()) else { return nil }
            value = trimmed
        } else { value = "https://" + trimmed }
        guard let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = components.host, !host.isEmpty, components.user == nil, components.password == nil else { return nil }
        return components.url
    }
    static func isYouTube(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return ["youtube.com", "www.youtube.com", "m.youtube.com", "youtu.be", "www.youtu.be", "music.youtube.com"].contains(host)
    }
}

struct VisualCue: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var address = ""
    var kind: VisualCueKind = .video
    var startSeconds = 0
    var url: URL? {
        guard let url = WebLink.url(address) else { return nil }
        guard kind == .video, startSeconds > 0, WebLink.isYouTube(url), var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        var items = components.queryItems ?? []
        items.removeAll { ["t", "start", "time_continue"].contains($0.name) }
        items.append(URLQueryItem(name: "t", value: "\(startSeconds)s"))
        components.queryItems = items
        return components.url
    }
    var label: String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? (url.map(WebLink.isYouTube) == true ? "YouTube demonstration" : kind.rawValue) : title
    }
    var validationError: String? {
        guard let url else { return "Paste a complete http or https web link for your visual cue." }
        if kind == .image && url.scheme?.lowercased() != "https" { return "Use an https link for an online image." }
        if title.count > 120 { return "Keep visual cue titles within 120 characters." }
        if !(0...86400).contains(startSeconds) { return "Use a video start time between 0 and 86,400 seconds." }
        return nil
    }
}
