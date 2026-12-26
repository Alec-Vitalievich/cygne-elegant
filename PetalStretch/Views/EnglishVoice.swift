import AVFoundation
import SwiftUI

@MainActor
enum EnglishVoice {
    static func installed() -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix("en-") && !$0.voiceTraits.contains(.isNoveltyVoice) && !$0.voiceTraits.contains(.isPersonalVoice)
        }.sorted { a, b in
            if a.language != b.language { return a.language < b.language }
            if a.quality != b.quality { return a.quality.rawValue > b.quality.rawValue }
            return a.name < b.name
        }
    }

    static func selected(_ id: String?, from voices: [AVSpeechSynthesisVoice]) -> AVSpeechSynthesisVoice? {
        if let id, let choice = voices.first(where: { $0.identifier == id }) { return choice }
        for region in ["en-AU", "en-GB", "en-US"] {
            if let voice = voices.first(where: { $0.language == region }) { return voice }
        }
        if let first = voices.first { return first }
        for region in ["en-AU", "en-GB", "en-US"] {
            if let fallback = AVSpeechSynthesisVoice(language: region), fallback.language.hasPrefix("en-") { return fallback }
        }
        return nil
    }

    static func label(_ voice: AVSpeechSynthesisVoice) -> String {
        let quality = voice.quality == .premium ? " · Premium" : voice.quality == .enhanced ? " · Enhanced" : ""
        return "\(voice.name) · \(voice.language.dropFirst(3))\(quality)"
    }

    static func utterance(_ text: String, voice: AVSpeechSynthesisVoice, rate: Double?) -> AVSpeechUtterance {
        let phrase = AVSpeechUtterance(string: text)
        phrase.voice = voice
        phrase.rate = Float(min(0.54, max(0.36, rate ?? 0.45)))
        phrase.volume = 0.86
        return phrase
    }
}

@MainActor
struct VoiceOptions: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var phase
    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var preview = GuideVoice()
    private var selected: AVSpeechSynthesisVoice? {
        EnglishVoice.selected(store.data.preferences.englishVoiceID, from: voices)
    }
    private var choice: Binding<String> {
        Binding(get: {
            let id = store.data.preferences.englishVoiceID ?? ""
            return voices.contains { $0.identifier == id } ? id : ""
        }, set: { id in
            preview.stop()
            store.data.preferences.englishVoiceID = id.isEmpty ? nil : id
        })
    }
    var body: some View {
        Section {
            Toggle("Recorded voice", isOn: Binding(get: { store.data.preferences.usesRecordedVoice }, set: { on in
                preview.stop()
                store.data.preferences.recordedVoice = on
            }))
            Picker(store.data.preferences.usesRecordedVoice ? "Voice for other names" : "English voice", selection: choice) {
                Text("Automatic · Prefer Australia").tag("")
                ForEach(voices, id: \.identifier) { voice in
                    Text(EnglishVoice.label(voice)).tag(voice.identifier)
                }
            }.pickerStyle(.navigationLink)
            if let voice = selected { LabeledContent("Using", value: EnglishVoice.label(voice)) }
            else { Text(store.data.preferences.usesRecordedVoice ? "Install an English voice to hear names that aren’t recorded." : "Install an English voice to hear spoken cues.") }
            if store.data.preferences.usesRecordedVoice || selected != nil {
                Slider(value: Binding(get: { store.data.preferences.speechRate ?? 0.45 },
                                      set: { store.data.preferences.speechRate = $0 }),
                       in: 0.36...0.54, step: 0.01) {
                    Text("Voice speed")
                } minimumValueLabel: { Text("Slower") } maximumValueLabel: { Text("Faster") }
                Button {
                    preview.say(SpokenCue.preview, preferences: store.data.preferences, iPhoneVoice: selected)
                } label: { Label("Preview voice", systemImage: "speaker.wave.2") }
            }
        } header: { Text("Spoken cues") } footer: {
            Text("The recorded voice says every move in Discover. Names you’ve written yourself use a voice from your iPhone, and Automatic prefers the highest quality Australian English voice installed. Download an Enhanced or Premium English voice in iPhone accessibility settings for a smoother sound. Changes apply to your next session.")
        }
        .onAppear { voices = EnglishVoice.installed() }
        .onChange(of: phase) { _, state in
            if state == .active { voices = EnglishVoice.installed() }
            else { preview.stop() }
        }
        .onDisappear { preview.stop() }
    }
}
