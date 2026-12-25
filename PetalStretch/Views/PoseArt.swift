import SwiftUI

@MainActor
struct PoseArt: View {
    var pose: Pose
    var photo: Data? = nil
    var mirrored = false
    var animate = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        GeometryReader { geometry in
            let edge = min(geometry.size.width, geometry.size.height)
            ZStack {
                LinearGradient(colors: [Petal.paper, Petal.background], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let photo, let uiImage = UIImage(data: photo) {
                    Image(uiImage: uiImage).resizable().scaledToFit().padding(5)
                } else {
                    Circle().fill(Petal.blush.opacity(0.42))
                        .frame(width: edge * 0.85, height: edge * 0.85)
                        .scaleEffect(expanded ? 1.12 : 0.95)
                        .onChange(of: animate && !reduceMotion, initial: true) { _, active in
                            if active {
                                withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { expanded = true }
                            } else {
                                withAnimation(nil) { expanded = false }
                            }
                        }
                    HStack(spacing: 3) {
                        Image("Sketch-" + pose.rawValue).resizable().scaledToFit()
                        if pose == .legSwings {
                            Image("Sketch-legBack").resizable().scaledToFit()
                        }
                    }
                    .padding(edge * 0.045)
                    .scaleEffect(x: (mirrored != (pose == .halfFrog)) ? -1 : 1, y: 1)
                    .blendMode(.multiply)
                }
            }.compositingGroup()
        }
        // The sketches are dark lines on white, so they keep a light tile in dark mode.
        .environment(\.colorScheme, .light)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityLabel(photo != nil ? "Your stretch photo" : pose == .custom ? "Ballet slippers" : "Sketch of \(pose.title)")
    }
}
