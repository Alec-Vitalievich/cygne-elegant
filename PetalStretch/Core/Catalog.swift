import Foundation

struct CatalogEntry: Identifiable {
    var pose: Pose
    var area: BodyArea
    var bothSides: Bool
    var instructions: String
    var aliases: [String]
    var id: String { pose.rawValue }
    var step: StretchStep { StretchStep(name: pose.title, bothSides: bothSides, area: area, pose: pose, instructions: instructions) }
}

enum Catalog {
    static let entries: [CatalogEntry] = [
        .init(pose: .legSwings, area: .lower, bothSides: true, instructions: "Stand tall and swing the named leg forward and back. Keep the arc controlled and use a barre for balance.", aliases: ["leg swing", "front and back swings", "battement"]),
        .init(pose: .hipRocks, area: .lower, bothSides: false, instructions: "Start in wide second position. Hinge with your back parallel to the floor and hands supported. Rock gently from side to side, lifting one forefoot at a time.", aliases: ["hip rock", "hip opener rocks", "second position rocks"]),
        .init(pose: .skandasana, area: .lower, bothSides: false, instructions: "Shift into a side lunge with one knee bent, the opposite leg long and its toes up. Move through centre to the other side.", aliases: ["skandasana", "scandanasa", "scandasana", "skandasana swift", "side lunge", "surfer’s lunge"]),
        .init(pose: .halfFrog, area: .lower, bothSides: true, instructions: "Support yourself on your forearms with one knee bent out to the side and the other leg extended sideways. The named side is the straight leg.", aliases: ["half frog", "half-frog", "single leg frog"]),
        .init(pose: .middleSplits, area: .lower, bothSides: false, instructions: "Face forward with the legs opening out to each side. Use support and stay within your usual range.", aliases: ["middle split", "side splits", "box split", "centre split", "center split"]),
        .init(pose: .foldLunge, area: .lower, bothSides: true, instructions: "Keep the back knee on the floor and shift the hips back. Extend the front leg with the heel down and toes up. Fold forward over that leg. The named side is the front leg.", aliases: ["forward fold lunge", "forward-fold lunge", "half split", "kneeling hamstring", "ardha hanumanasana", "lunge forward fold"]),
        .init(pose: .reverseQuad, area: .lower, bothSides: true, instructions: "In a low lunge, keep the front knee bent. Bend the back knee on the mat and reach back for the foot. The named side is the back leg.", aliases: ["reverse quad", "quad lunge", "low lunge quad", "kneeling quad", "lunge quad stretch"]),
        .init(pose: .frontSplits, area: .lower, bothSides: true, instructions: "Extend the named leg forward and the other behind you. Use support at your usual depth.", aliases: ["front split", "hanumanasana", "sagittal split"]),
        .init(pose: .swanArms, area: .upper, bothSides: false, instructions: "Let the arms float out and up. Lead with the elbows, then let the wrists and fingertips follow softly as you lower.", aliases: ["swan arm", "swan wing", "port de bras"]),
        .init(pose: .camel, area: .back, bothSides: false, instructions: "Kneel tall with your thighs upright. Lift your chest into a familiar backbend, supporting your hands on your hips or heels.", aliases: ["camel pose", "ustrasana", "camel"]),
        .init(pose: .pancake, area: .lower, bothSides: false, instructions: "Sit in a wide straddle and hinge forward from your hips between the legs, reaching both arms ahead.", aliases: ["pancake", "seated straddle fold", "straddle forward fold"]),
        .init(pose: .arabesque, area: .lower, bothSides: true, instructions: "Stand on one leg and lift the named leg straight behind you. Keep the waist long and lower with control.", aliases: ["arabesque", "rear leg lift"]),
        .init(pose: .seal, area: .back, bothSides: false, instructions: "From lying face down, press into your palms to lift your chest. Keep your hips supported and soften your elbows as needed.", aliases: ["seal stretch", "seal pose", "high cobra"]),
        .init(pose: .extensions, area: .back, bothSides: false, instructions: "Lie face down with your arms reaching back, hands off the floor. Lift the chest a little, then lower with control.", aliases: ["back extension", "prone trunk lift", "prone chest lift"]),
        .init(pose: .bowLift, area: .back, bothSides: false, instructions: "From your stomach, bend both knees and take hold of the ankles. Lift the chest and thighs together, then ease down.", aliases: ["bow pose", "bow lift", "dhanurasana"]),
        .init(pose: .bentBridge, area: .fullBody, bothSides: false, instructions: "Full backbend on hands and feet with both knees bent. Use only a bridge variation you have learnt with a teacher.", aliases: ["bent knee bridge", "bent-knee bridge", "bridge bent", "bridge with bent knees", "bent leg bridge", "wheel pose"]),
        .init(pose: .straightBridge, area: .fullBody, bothSides: false, instructions: "Full backbend on hands and feet with both legs lengthened. Use only if you already practise this advanced variation with a teacher.", aliases: ["straight leg bridge", "straight-leg bridge", "straight knee bridge", "straight-knee bridge", "bridge straight", "bridge with straight", "straightened knees"]),
        .init(pose: .reach, area: .upper, bothSides: false, instructions: "Stand comfortably with soft knees. Reach your arms up within a comfortable range. Keep your ribs relaxed and breathe normally.", aliases: ["overhead reach", "upward reach"]),
        .init(pose: .shoulder, area: .upper, bothSides: true, instructions: "Bring one arm across your chest. Use the opposite forearm to support it above the elbow. Keep the shoulder down; do not pull hard.", aliases: ["cross body", "cross-body", "shoulder stretch"]),
        .init(pose: .triceps, area: .upper, bothSides: true, instructions: "Raise one arm and bend the elbow so your hand rests behind your head. Lightly support the raised elbow with your other hand. Keep your neck relaxed.", aliases: ["tricep"]),
        .init(pose: .neck, area: .upper, bothSides: true, instructions: "Sit or stand tall. Gently tilt one ear toward the shoulder without lifting that shoulder. Use a small comfortable range and do not pull on your head.", aliases: ["neck tilt", "neck stretch"]),
        .init(pose: .chest, area: .upper, bothSides: true, instructions: "Rest a forearm against a doorway with the elbow below or near shoulder height. Turn away very slightly until you feel a gentle stretch across the chest. Keep the shoulder comfortable.", aliases: ["doorway", "chest stretch"]),
        .init(pose: .sideBend, area: .upper, bothSides: true, instructions: "Stand with your feet comfortably apart. Reach one arm overhead and lean a little to the opposite side. Keep both feet grounded and avoid twisting. Left means stretch the left side of your body.", aliases: ["side reach", "side bend", "side stretch"]),
        .init(pose: .hamstring, area: .lower, bothSides: true, instructions: "Lie on your back with one foot on the floor. Lift the other leg and support behind the thigh, below the knee. Gently straighten the lifted knee as far as comfortable. Do not pull on the knee joint.", aliases: ["hamstring"]),
        .init(pose: .butterfly, area: .lower, bothSides: false, instructions: "Sit tall with the soles of your feet together. Hold your feet or ankles and let your knees relax outward. Do not push your knees down; move your feet farther away if needed.", aliases: ["butterfly", "inner thigh"]),
        .init(pose: .calf, area: .lower, bothSides: true, instructions: "Place your hands against a wall. Step the stretching leg back with toes facing forward and heel grounded. Bend the front knee and lean gently toward the wall.", aliases: ["calf", "calves"]),
        .init(pose: .quad, area: .lower, bothSides: true, instructions: "Use a wall or stable chair for balance. Bend one knee and hold that ankle behind you if comfortable. Keep the knees close and your body upright. Avoid arching your lower back.", aliases: ["quadricep", "quad stretch", "standing quad"]),
        .init(pose: .figureFour, area: .back, bothSides: true, instructions: "Lie on your back with knees bent. Rest one ankle above the opposite knee. Hold behind the supporting thigh and bring it toward you gently. Avoid pressure on the crossed knee.", aliases: ["figure four", "figure 4", "glute stretch"]),
        .init(pose: .child, area: .back, bothSides: false, instructions: "From hands and knees, ease your hips back toward your heels and reach your hands forward. Use a cushion if helpful. Choose another stretch if kneeling is uncomfortable.", aliases: ["child's pose", "child’s pose", "child pose"]),
        .init(pose: .forwardLunge, area: .lower, bothSides: true, instructions: "The side shown is the foot you step forward with.", aliases: ["forward lunge", "front lunge"]),
        .init(pose: .reverseLunge, area: .lower, bothSides: true, instructions: "The side shown is the foot you step back with.", aliases: ["reverse lunge", "backward lunge"]),
        .init(pose: .lunge, area: .back, bothSides: true, instructions: "Kneel on a cushion with the other foot in front. Keep your torso tall and gently tuck your pelvis. Shift forward a little without arching your back. Left means the left knee is on the mat.", aliases: ["hip flexor", "kneeling lunge", "low lunge"]),
        .init(pose: .catCow, area: .back, bothSides: false, instructions: "On hands and knees, gently round your back as you breathe out, then return through neutral to a small comfortable arch as you breathe in. Move slowly. The drawing shows the rounded position.", aliases: ["cat cow", "cat-cow", "cat–cow"]),
        .init(pose: .seatedTwist, area: .back, bothSides: true, instructions: "Sit comfortably on a cushion or chair. Lengthen through your spine and turn your chest a little to one side. Keep the movement easy and avoid pulling yourself further with your arms. Left means turning left.", aliases: ["seated twist", "seated spinal twist"]),
        .init(pose: .seatedSide, area: .upper, bothSides: true, instructions: "Sit cross-legged or on a chair. Rest one hand beside you and reach the other arm overhead. Lean a little toward the supporting hand while keeping your sitting bones grounded. Left means lengthening the left side.", aliases: ["seated side", "seated side bend"]),
        .init(pose: .seatedHamstring, area: .lower, bothSides: true, instructions: "Sit with one leg comfortably extended and the other bent. Keep a soft bend in the extended knee and tip forward from your hips. Stop before your back rounds strongly. Left means the left leg is extended.", aliases: ["seated hamstring", "single leg seated fold"]),
        .init(pose: .standingFold, area: .lower, bothSides: false, instructions: "Stand with feet comfortably apart. Soften your knees and hinge forward from your hips, resting your hands on your thighs or a stable support if needed. Keep the movement easy and rise slowly afterward.", aliases: ["standing fold", "forward fold", "standing forward bend"]),
        .init(pose: .kneeChest, area: .back, bothSides: true, instructions: "Lie on your back. Support behind one thigh and gently bring that knee toward your chest. Keep the other leg in a comfortable position, bent or relaxed on the mat. Avoid pulling on the kneecap.", aliases: ["knee to chest", "single knee to chest"]),
        .init(pose: .supineTwist, area: .back, bothSides: true, instructions: "Lie on your back with knees bent and feet on the mat. Ease both knees a small distance toward one side, keeping your shoulders relaxed. Use cushions for support. Left means knees move left.", aliases: ["supine twist", "lying twist", "lying knee twist"]),
        .init(pose: .openBook, area: .back, bothSides: true, instructions: "Lie on your side with knees bent and arms reaching forward. Open your top arm gently toward the other side while keeping the knees supported together. Follow the hand only as far as your neck feels comfortable. Left means your left arm is on top.", aliases: ["open book", "open-book"]),
        .init(pose: .puppy, area: .upper, bothSides: false, instructions: "From hands and knees, keep your hips roughly over your knees and walk your hands forward. Let your chest lower only as far as comfortable. Support your forehead and avoid forcing your shoulders or lower back.", aliases: ["puppy stretch", "puppy pose"]),
        .init(pose: .downDog, area: .fullBody, bothSides: false, instructions: "From hands and knees, tuck your toes and lift your hips up and back. Keep your knees generously bent and your heels lifted if needed. Lengthen your back without forcing your heels down. Use a wall version if weight through your hands is uncomfortable.", aliases: ["downward dog", "down dog", "downward facing dog"]),
        .init(pose: .cobra, area: .back, bothSides: false, instructions: "Lie face down with hands near your lower ribs. Gently lift your chest a little, keeping your elbows bent and pelvis supported by the mat. Use a small range and lower down if your back feels compressed.", aliases: ["low cobra", "cobra pose"]),
        .init(pose: .sphinx, area: .back, bothSides: false, instructions: "Lie on your front and rest on your forearms with elbows near your shoulders. Let your chest open gently while your pelvis stays on the mat. Keep your neck long and use a smaller lift if needed.", aliases: ["sphinx"]),
        .init(pose: .pigeon, area: .back, bothSides: true, instructions: "Use the supported pigeon position only if it is already familiar and comfortable for you. Support the front hip with a cushion, keep the front knee comfortable and extend the other leg behind. Choose lying figure four instead if the knee or hip feels strained. Left means the left leg is in front.", aliases: ["supported pigeon", "pigeon stretch", "pigeon pose"]),
        .init(pose: .reclinedButterfly, area: .lower, bothSides: false, instructions: "Lie back with the soles of your feet together and knees relaxed outward. Place cushions beneath both thighs so the hips feel supported. Let the legs rest rather than pressing them toward the floor.", aliases: ["reclined butterfly", "lying butterfly", "supine butterfly"]),
        .init(pose: .wrist, area: .upper, bothSides: true, instructions: "Reach one arm forward with a soft elbow and palm facing down. Let the wrist bend gently so the fingers point toward the floor. Support the back of that hand lightly with your other hand; use very little pressure. Left means the left wrist is stretched.", aliases: ["wrist extensor", "wrist stretch"])
    ]

    static func suggestion(for name: String) -> CatalogEntry? {
        let key = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard key.count >= 4 else { return nil }
        if let exact = entries.first(where: { $0.pose.title.lowercased() == key || $0.aliases.contains(key) }) { return exact }
        // Prefer a specific name (e.g. seated hamstring) over a generic match.
        return entries.compactMap { entry -> (Int, CatalogEntry)? in
            guard let score = entry.aliases.filter({ key.contains($0) }).map(\.count).max() else { return nil }
            return (score, entry)
        }.max(by: { $0.0 < $1.0 })?.1
    }

    static func steps(_ poses: [Pose], seconds: Int = 30) -> [StretchStep] {
        poses.compactMap { pose in entries.first { $0.pose == pose }.map { var s = $0.step; s.seconds = seconds; return s } }
    }

    static let templates: [Routine] = {
        [
            Routine(name: "Morning softness", subtitle: "Make a little space for the day", symbol: "sun.max", emoji: "🦢", steps: steps([.reach, .sideBend, .catCow, .child]), restSeconds: 5, isFavorite: true),
            Routine(name: "The desk reset", subtitle: "A gentle pause between tasks", symbol: "laptopcomputer", steps: steps([.neck, .shoulder, .chest, .reach], seconds: 20), restSeconds: 5),
            Routine(name: "After ballet", subtitle: "A gentle cooldown to make your own", symbol: "figure.ballet", emoji: "🩰", steps: steps([.calf, .quad, .hamstring, .butterfly, .lunge], seconds: 25), restSeconds: 8),
            Routine(name: "Lunge duet", subtitle: "Forward and reverse on each side", symbol: "figure.ballet", emoji: "🎀", steps: steps([.forwardLunge, .reverseLunge]), groupSides: true),
            Routine(name: "Evening exhale", subtitle: "Slow down and settle in", symbol: "moon.stars", steps: steps([.catCow, .child, .figureFour, .butterfly], seconds: 30), restSeconds: 8)
        ]
    }()

    /// Longer flows in Discover. New installations start with the templates only.
    static let flows: [Routine] = [
        Routine(name: "Toward front splits", subtitle: "Hips and hamstrings first. Best after a short warm-up.", symbol: "sparkles", emoji: "🌷", steps: steps([.legSwings, .lunge, .foldLunge, .reverseQuad, .hamstring, .frontSplits]), prepareSeconds: 10, restSeconds: 8),
        Routine(name: "Toward middle splits", subtitle: "Open the inner thighs a little at a time. Best after a short warm-up.", symbol: "sparkles", emoji: "🌼", steps: steps([.hipRocks, .skandasana, .butterfly, .halfFrog, .pancake, .middleSplits], seconds: 40), prepareSeconds: 10, restSeconds: 10),
        Routine(name: "A softer back", subtitle: "Slow, small movements for the whole spine", symbol: "leaf", emoji: "🌿", steps: steps([.catCow, .sphinx, .child, .puppy, .openBook, .supineTwist]), prepareSeconds: 10, restSeconds: 8),
        Routine(name: "Swan arms", subtitle: "Shoulders, wrists and a long side reach", symbol: "sparkles", emoji: "🕊️", steps: steps([.shoulder, .triceps, .seatedSide, .wrist, .reach, .swanArms], seconds: 20), restSeconds: 5),
        Routine(name: "Before bed", subtitle: "Lying down, with nothing to hurry for", symbol: "moon.stars", emoji: "🌙", steps: steps([.kneeChest, .figureFour, .supineTwist, .reclinedButterfly], seconds: 45), prepareSeconds: 10, restSeconds: 10)
    ]
    /// New installations already have the templates under Routines, so the longer flows come first.
    static let starters = flows + templates
}
