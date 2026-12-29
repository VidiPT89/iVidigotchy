import SwiftUI

/// Circles shrink towards a ring; tap as they meet it. Timing is judged
/// against the clock, not the frame, so it is fair at any frame rate.
///
/// By ear there is no ring to watch: each beat beeps and the tap answers it.
struct RhythmGame: View {
    let level: Int
    let finish: (Int, Bool) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var height

    private static let approach: TimeInterval = 1.2
    private static let beats: [Double] = [0, 0.7, 1.4, 2.1, 2.45, 2.8, 3.5, 4.2, 4.55, 4.9, 5.6, 6.3, 6.65, 7.0, 7.7, 8.4]
    static let winningScore = 100

    /// The same tune, a little faster each level.
    static func pattern(level: Int) -> [Double] { beats.map { $0 / (1 + 0.07 * Double(level - 1)) } }
    private var pattern: [Double] { Self.pattern(level: level) }

    @State private var start = Date().addingTimeInterval(2)
    @State private var judged: [Int: Judgement] = [:]
    @State private var score = 0
    @State private var lastJudgement: Judgement?
    @State private var flash = 0
    @State private var done = false
    @State private var reaction: Reaction?
    @State private var pausedAt: Date?
    /// When each beep reaches the ear, on the round's own clock.
    @State private var heardAt: [Int: TimeInterval] = [:]
    /// Decided when the round starts: VoiceOver may come and go meanwhile.
    @State private var byEar = false

    /// How long a beat waits for its tap before it counts as missed.
    private var patience: TimeInterval { byEar ? Self.answerTime : 0.2 }
    private static let answerTime: TimeInterval = 0.45
    /// A player who has caught the rhythm may land just before the beep.
    private static let headStart: TimeInterval = 0.12

    enum Judgement: Equatable {
        case perfect, good, miss
        var points: Int { self == .perfect ? 10 : self == .good ? 5 : 0 }
        var key: String { self == .perfect ? "rhythm.perfect" : self == .good ? "rhythm.good" : "rhythm.miss" }

        /// A tap `offset` seconds away from its beat, or nil when it is too
        /// far to belong to it. By eye the tap lands on the beat, early or
        /// late. By ear it answers the beep, so what is judged is how
        /// quickly it comes.
        static func of(offset: TimeInterval, byEar: Bool) -> Judgement? {
            if byEar {
                guard offset >= -RhythmGame.headStart, offset < RhythmGame.answerTime else { return nil }
                return offset < 0.32 ? .perfect : .good
            }
            let distance = abs(offset)
            guard distance < 0.35 else { return nil }
            return distance < 0.08 ? .perfect : distance < 0.18 ? .good : .miss
        }
    }

    /// Which beat a tap answers by ear, and how well. `heard` holds when
    /// each beep already sent reaches the ear; the others are still due at
    /// their own time plus `delay`. Beats can follow each other faster
    /// than the answering window, so a beat no longer worth answering is
    /// skipped: one missed beat must not drag the next ones down with it.
    static func answer(at elapsed: TimeInterval, pattern: [Double], heard: [Int: TimeInterval],
                       judged: Set<Int>, delay: TimeInterval = 0) -> (index: Int, judgement: Judgement)? {
        for index in pattern.indices where !judged.contains(index) {
            let due = heard[index] ?? pattern[index] + delay
            if let judgement = Judgement.of(offset: elapsed - due, byEar: true) { return (index, judgement) }
        }
        return nil
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = (pausedAt ?? timeline.date).timeIntervalSince(start)
            ZStack {
                VStack(spacing: 10) {
                    Text(model.t("game.score", score))
                        .font(.rounded(22, .heavy))
                        .foregroundStyle(palette.text)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(score)))
                    if elapsed < 0 {
                        Text(model.t("game.ready")).font(.rounded(18, .bold)).foregroundStyle(palette.primary)
                    } else if let lastJudgement {
                        Text(model.t(lastJudgement.key))
                            .font(.rounded(22, .heavy))
                            .foregroundStyle(lastJudgement == .miss ? palette.danger : palette.success)
                            .id(flash)
                            .transition(.scale.combined(with: .opacity))
                    }
                    if height != .compact { Spacer() }
                }
                .padding(.top, height == .compact ? 0 : 70)
                // Sideways the rings need the whole height, so these step aside.
                .frame(maxWidth: .infinity, alignment: height == .compact ? .leading : .center)
                .padding(.horizontal, 24)

                ring(elapsed: elapsed)

                VStack {
                    if height != .compact { Spacer() }
                    PetView(stage: model.pet.stage, form: model.pet.form, mood: .happy, heritage: model.pet.heritage, hat: model.household.hat,
                            reaction: reaction)
                        .frame(width: 150, height: 150)
                        .padding(.bottom, height == .compact ? 0 : 24)
                }
                .frame(maxWidth: .infinity, alignment: height == .compact ? .trailing : .center)
            }
            .onChange(of: Int(elapsed * 20)) { _, _ in
                guard scenePhase == .active else { return }
                if byEar { soundBeats(elapsed: elapsed) }
                expireMissed(elapsed: elapsed)
            }
        }
        .onAppear {
            byEar = model.playsByEar
            guard byEar else { return }
            model.audio.setGuiding(true)
            // Room for the instructions before the first beep.
            start = Date().addingTimeInterval(8)
            // After VoiceOver has read the new screen, or it talks over this.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { model.say(model.t("rhythm.byEar")) }
        }
        .onDisappear { model.audio.setGuiding(false) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, let pausedAt {
                start = start.addingTimeInterval(Date().timeIntervalSince(pausedAt))
                self.pausedAt = nil
            } else if phase != .active, pausedAt == nil {
                pausedAt = Date()
            }
        }
        // The whole screen is the drum.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { tap() }
        .accessibilityElement(children: byEar ? .ignore : .contain)
        .accessibilityLabel(byEar ? model.t("a11y.playArea") : "")
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    private func ring(elapsed: TimeInterval) -> some View {
        ZStack {
            Circle()
                .stroke(palette.primary, lineWidth: 8)
                .frame(width: 120, height: 120)
                .shadow(color: palette.primary.opacity(0.6), radius: 12)
            Text(model.t("rhythm.tap"))
                .font(.rounded(22, .heavy))
                .foregroundStyle(palette.primary)
            ForEach(pattern.indices, id: \.self) { i in
                let until = pattern[i] - elapsed
                if judged[i] == nil, until > -0.2, until < Self.approach {
                    let scale = 1 + max(0, until) / Self.approach * 1.8
                    Circle()
                        .stroke(palette.primaryLight.opacity(0.9), lineWidth: 6)
                        .frame(width: 120, height: 120)
                        .scaleEffect(scale)
                        .opacity(min(1, (Self.approach - until) / 0.3))
                }
            }
        }
    }

    private func tap() {
        let now = Date()
        let elapsed = now.timeIntervalSince(start)
        guard scenePhase == .active, elapsed > -0.3, !done else { return }
        if byEar {
            guard let answer = Self.answer(at: elapsed, pattern: pattern, heard: heardAt,
                                           judged: Set(judged.keys), delay: model.audio.outputDelay)
            else {
                model.audio.play(.miss, isGuide: true)
                return
            }
            record(answer.judgement, for: answer.index)
            return
        }
        let candidates = pattern.indices.filter { judged[$0] == nil }
        guard let index = candidates.min(by: { abs(pattern[$0] - elapsed) < abs(pattern[$1] - elapsed) }) else { return }
        guard let judgement = Judgement.of(offset: elapsed - pattern[index], byEar: false) else {
            model.audio.play(.miss)
            return
        }
        record(judgement, for: index)
    }

    private func soundBeats(elapsed: TimeInterval) {
        for i in pattern.indices where heardAt[i] == nil && pattern[i] <= elapsed {
            heardAt[i] = elapsed + model.audio.outputDelay
            // A beat answered a moment early has had its say already.
            guard judged[i] == nil else { continue }
            model.audio.play(.beat, isGuide: true)
            model.haptics.play(.tap, isGuide: true)
        }
    }

    private func expireMissed(elapsed: TimeInterval) {
        for i in pattern.indices where judged[i] == nil && (heardAt[i] ?? pattern[i]) - elapsed < -patience {
            record(.miss, for: i)
        }
    }

    private func record(_ judgement: Judgement, for index: Int) {
        judged[index] = judgement
        score += judgement.points
        reaction = Reaction(face: judgement == .miss ? .refusing : .laughing, until: Date().addingTimeInterval(0.4))
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
            lastJudgement = judgement
            flash += 1
        }
        model.audio.play(judgement == .miss ? .miss : .hit, isGuide: byEar)
        model.haptics.play(judgement == .miss ? .warning : .tap)
        if judged.count == pattern.count, !done {
            done = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                finish(score, score >= Self.winningScore)
            }
        }
    }
}
