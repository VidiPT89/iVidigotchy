import CoreMotion
import SpriteKit
import SwiftUI

/// Stars fall, the pet catches them. Drag to move, or tilt the device.
/// Rain clouds cost points. Thirty seconds on the clock.
///
/// By ear, a beep a few times a second says where the next star is.
final class CatchStarsScene: SKScene {

    /// Where the pet should go next, for a player who cannot see the sky.
    enum Guide: Equatable {
        case left, right
        /// The star is coming straight down on the pet.
        case here
        /// A cloud will land on the pet first.
        case danger

        /// `stars` and `clouds` are what is still falling, anywhere above
        /// the pet. The lowest star is the one to go for.
        static func toward(stars: [CGPoint], clouds: [CGPoint], pet: CGPoint) -> Guide? {
            let star = stars.filter { $0.y > pet.y }.min { $0.y < $1.y }
            // A cloud about to land comes first, star or no star.
            let reach = star.map { $0.y } ?? pet.y + 300
            if clouds.contains(where: { $0.y > pet.y && $0.y < reach && abs($0.x - pet.x) < 55 }) { return .danger }
            guard let star else { return nil }
            let gap = star.x - pet.x
            if abs(gap) <= 32 { return .here }
            return gap < 0 ? .left : .right
        }
    }

    var onGuide: ((Guide) -> Void)?
    /// Beeps towards the stars, and waits for the instructions to be read.
    var guides = false
    private var guideTimer: TimeInterval = 0

    var onScore: ((Int) -> Void)?
    var onTime: ((Int) -> Void)?
    var onFinish: ((Int) -> Void)?
    var onCatch: ((Bool) -> Void)?

    private let pet = SKSpriteNode()
    private var petTexture: SKTexture?
    private var targetX: CGFloat?
    private var score = 0
    private var remaining: TimeInterval = 30
    private var lastUpdate: TimeInterval = 0
    private var spawnTimer: TimeInterval = 0
    private var running = false
    private var suspended = false
    private let motion = CMMotionManager()

    init(size: CGSize, petImage: UIImage?) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
        if let petImage { petTexture = SKTexture(image: petImage) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMove(to view: SKView) {
        guard pet.parent == nil else { return }
        pet.texture = petTexture
        pet.size = CGSize(width: 110, height: 110)
        pet.position = CGPoint(x: size.width / 2, y: 90)
        addChild(pet)
        if motion.isAccelerometerAvailable {
            motion.accelerometerUpdateInterval = 1 / 60
            motion.startAccelerometerUpdates()
        }
        run(.sequence([.wait(forDuration: guides ? 13 : 0.8), .run { [weak self] in self?.running = true }]))
    }

    override func willMove(from view: SKView) {
        stop()
    }

    func setSuspended(_ value: Bool) {
        suspended = value
        isPaused = value
        lastUpdate = 0
        targetX = nil
        if value {
            motion.stopAccelerometerUpdates()
        } else if pet.parent != nil, remaining > 0, motion.isAccelerometerAvailable {
            motion.startAccelerometerUpdates()
        }
    }

    func stop() {
        running = false
        removeAllActions()
        motion.stopAccelerometerUpdates()
        onScore = nil
        onTime = nil
        onFinish = nil
        onCatch = nil
        onGuide = nil
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdate == 0 ? 0 : min(0.05, currentTime - lastUpdate)
        lastUpdate = currentTime
        guard running, !suspended else { return }

        let before = Int(ceil(remaining))
        remaining -= dt
        if Int(ceil(remaining)) != before { onTime?(max(0, Int(ceil(remaining)))) }
        if remaining <= 0 {
            running = false
            motion.stopAccelerometerUpdates()
            onFinish?(score)
            return
        }

        movePet(dt: dt)
        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawn()
            // Faster as time runs out.
            spawnTimer = 0.35 + remaining / 30 * 0.45
        }
        checkCatches()
        if guides { guide(dt: dt) }
    }

    private func guide(dt: TimeInterval) {
        guideTimer -= dt
        guard guideTimer <= 0 else { return }
        guideTimer = 0.24
        let falling = children.filter { $0 !== pet && $0.name != nil }
        let stars = falling.filter { $0.name != "cloud" }.map(\.position)
        let clouds = falling.filter { $0.name == "cloud" }.map(\.position)
        if let guide = Guide.toward(stars: stars, clouds: clouds, pet: pet.position) { onGuide?(guide) }
    }

    private func movePet(dt: TimeInterval) {
        var x = pet.position.x
        if let targetX {
            x += (targetX - x) * min(1, CGFloat(dt) * 14)
        } else if let data = motion.accelerometerData {
            let facing = view?.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
            x += CGFloat(Self.tilt(x: data.acceleration.x, y: data.acceleration.y, facing: facing)) * 900 * CGFloat(dt)
        }
        x = max(50, min(size.width - 50, x))
        let lean = (x - pet.position.x) * 0.02
        pet.position.x = x
        pet.zRotation = -max(-0.3, min(0.3, lean))
    }

    /// How much the device leans to the right of the screen. The sensor's axes
    /// are fixed to the device, so they swap when it is held sideways.
    nonisolated static func tilt(x: Double, y: Double, facing: UIInterfaceOrientation) -> Double {
        switch facing {
        case .landscapeRight: return -y
        case .landscapeLeft: return y
        case .portraitUpsideDown: return -x
        default: return x
        }
    }

    private func spawn() {
        let bad = Int.random(in: 0..<100) < 22
        let golden = !bad && Int.random(in: 0..<100) < 12
        let node: SKNode
        if bad {
            let cloud = SKLabelNode(text: "🌧️")
            cloud.fontSize = 42
            cloud.verticalAlignmentMode = .center
            cloud.name = "cloud"
            node = cloud
        } else {
            let star = SKShapeNode(path: PetRenderer.starPath(center: .zero, radius: golden ? 22 : 16).cgPath)
            star.fillColor = UIColor(Color(hex: golden ? 0xFFE27A : 0xFCBB00))
            star.strokeColor = UIColor(Color(hex: 0xDD7400))
            star.lineWidth = 2
            star.glowWidth = golden ? 4 : 0
            star.name = golden ? "gold" : "star"
            star.run(.repeatForever(.rotate(byAngle: .pi, duration: 1.2)))
            node = star
        }
        node.position = CGPoint(x: .random(in: 30...(max(31, size.width - 30))), y: size.height + 30)
        addChild(node)
        let fall = SKAction.moveTo(y: -40, duration: .random(in: 2.2...3.4) * (0.6 + remaining / 30 * 0.4))
        node.run(.sequence([fall, .removeFromParent()]))
    }

    private func checkCatches() {
        let catchZone = CGRect(x: pet.position.x - 50, y: pet.position.y - 20, width: 100, height: 80)
        for node in children where node !== pet && node.name != nil {
            guard catchZone.contains(node.position) else { continue }
            let good = node.name != "cloud"
            score = max(0, score + (node.name == "gold" ? 3 : good ? 1 : -3))
            onScore?(score)
            onCatch?(good)
            burst(at: node.position, good: good)
            node.removeFromParent()
            pet.run(.sequence([.scale(to: good ? 1.15 : 0.85, duration: 0.08), .scale(to: 1, duration: 0.12)]))
        }
    }

    private func burst(at point: CGPoint, good: Bool) {
        for _ in 0..<8 {
            let dot = SKShapeNode(circleOfRadius: 4)
            dot.fillColor = good ? UIColor(Color(hex: 0xFCBB00)) : UIColor(Color(hex: 0x8FB3D9))
            dot.strokeColor = .clear
            dot.position = point
            addChild(dot)
            let v = CGVector(dx: .random(in: -60...60), dy: .random(in: 10...80))
            dot.run(.sequence([.group([.move(by: v, duration: 0.45), .fadeOut(withDuration: 0.45)]), .removeFromParent()]))
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        targetX = touches.first?.location(in: self).x
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        targetX = touches.first?.location(in: self).x
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        targetX = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        targetX = nil
    }
}

struct CatchStarsGame: View {
    let level: Int
    let finish: (Int, Bool) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var scene: CatchStarsScene?
    @State private var score = 0
    @State private var time = 30

    /// A pet left standing in the middle catches about a dozen on its own.
    /// Following beeps is slower than following the eye, so less is asked.
    static func goal(level: Int, byEar: Bool = false) -> Int { (byEar ? 12 : 18) + 2 * level }
    private var goal: Int { Self.goal(level: level, byEar: byEar) }
    /// Decided when the round starts: VoiceOver may come and go meanwhile.
    @State private var byEar = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                SkyView(clock: Date(), reduceMotion: true).ignoresSafeArea()
                if let scene {
                    SpriteView(scene: scene, options: [.allowsTransparency])
                        .ignoresSafeArea()
                        .accessibilityElement()
                        .accessibilityLabel(model.t("a11y.playArea"))
                        .accessibilityAddTraits(.allowsDirectInteraction)
                }
                VStack(spacing: 8) {
                    HStack(spacing: 14) {
                        label("star.fill", "\(score) / \(goal)")
                        label("timer", model.t("stars.time", time))
                    }
                    Text(model.t("stars.hint"))
                        .font(.rounded(13, .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(.black.opacity(0.3), in: Capsule())
                }
                .padding(.top, 76)
                .allowsHitTesting(false)
                .accessibilityHidden(byEar)
            }
            .onAppear { makeScene(size: geo.size) }
            .onDisappear {
                scene?.stop()
                scene = nil
                model.audio.setGuiding(false)
            }
            .onChange(of: scenePhase) { _, phase in scene?.setSuspended(phase != .active) }
        }
    }

    private func label(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.rounded(18, .heavy))
            .monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(.black.opacity(0.35), in: Capsule())
    }

    private func makeScene(size: CGSize) {
        guard scene == nil else { return }
        byEar = model.playsByEar
        let byEar = byEar
        let renderer = ImageRenderer(content:
            Canvas { ctx, s in
                var pose = PetPose()
                pose.face = .happy
                pose.shadow = false
                PetRenderer.draw(&ctx, in: s, look: PetAppearance.of(stage: model.pet.stage, form: model.pet.form, heritage: model.pet.heritage),
                                 pose: pose, hat: model.household.hat)
            }
            .frame(width: 220, height: 220))
        renderer.scale = 2
        let scene = CatchStarsScene(size: size, petImage: renderer.uiImage)
        scene.onScore = { value in score = value }
        scene.onTime = { value in time = value }
        scene.onCatch = { good in
            model.audio.play(good ? .star : .miss, isGuide: byEar)
            model.haptics.play(good ? .tap : .warning)
        }
        scene.onFinish = { value in finish(value, value >= goal) }
        if byEar {
            model.audio.setGuiding(true)
            scene.guides = true
            scene.onGuide = { guide in
                switch guide {
                case .left: model.audio.play(.guideLeft, pan: -1, isGuide: true)
                case .right: model.audio.play(.guideRight, pan: 1, isGuide: true)
                case .here: model.audio.play(.guideHere, isGuide: true)
                case .danger: model.audio.play(.guideDanger, isGuide: true)
                }
            }
            // After VoiceOver has read the new screen, or it talks over this.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { model.say(model.t("stars.byEar")) }
        }
        self.scene = scene
    }
}
