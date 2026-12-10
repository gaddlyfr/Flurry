import AppKit
import QuartzCore

/// Widok z warstwami CAEmitterLayer — cząsteczki renderuje serwer Core Animation (GPU), nie nasz proces.
final class WeatherEffectView: NSView {
    private(set) var emitters: [CAEmitterLayer] = []
    /// Parametry, z którymi zbudowano bieżące warstwy (do płynnej zmiany bez restartu).
    private(set) var builtSpecs: [EmitterSpec] = []
    private let flashLayer = CALayer()
    private var lightningTimer: Timer?
    private var current: (effect: ScreenEffect, strength: Double, slant: Double)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
        flashLayer.backgroundColor = CGColor(red: 0.92, green: 0.9, blue: 1, alpha: 1)
        flashLayer.opacity = 0
        layer?.addSublayer(flashLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { false }

    private var builtForSize: CGSize = .zero

    override func layout() {
        super.layout()
        flashLayer.frame = bounds
        // Przebudowa tylko przy faktycznej zmianie rozmiaru — każda przebudowa zaczyna opady od pustej góry ekranu.
        if let current, bounds.size != builtForSize {
            apply(effect: current.effect, strength: current.strength, slant: current.slant, force: true)
        }
    }

    /// Ustawia efekt. Ten sam rodzaj opadów (np. śnieg słabszy/mocniejszy, inny wiatr) zmienia się płynnie,
    /// bez restartu; nowy rodzaj zaczyna od razu z cząsteczkami na całym ekranie, a stare dolatują do końca.
    func apply(effect: ScreenEffect, strength: Double, slant: Double, force: Bool = false) {
        if !force, let current, current.effect == effect, current.strength == strength, current.slant == slant { return }
        current = (effect, strength, slant)

        let specs = EmitterSpec.specs(for: effect, screen: bounds.size, strength: strength, slant: slant)
        if !force, bounds.size == builtForSize, EmitterSpec.canUpdateInPlace(from: builtSpecs, to: specs) {
            for (emitter, spec) in zip(emitters, specs) { update(emitter, with: spec) }
            builtSpecs = specs
            updateLightning(EmitterSpec.hasLightning(effect))
            return
        }

        for old in emitters {
            old.birthRate = 0
            let maxLifetime = (old.emitterCells ?? []).map { Double($0.lifetime + $0.lifetimeRange) }.max() ?? 0
            DispatchQueue.main.asyncAfter(deadline: .now() + maxLifetime + 0.5) { [weak old] in old?.removeFromSuperlayer() }
        }
        emitters = []

        builtForSize = bounds.size
        builtSpecs = specs
        for spec in specs {
            let emitter = makeEmitter(spec)
            layer?.insertSublayer(emitter, below: flashLayer)
            emitters.append(emitter)
        }
        updateLightning(EmitterSpec.hasLightning(effect))
    }

    private func makeEmitter(_ spec: EmitterSpec) -> CAEmitterLayer {
        let emitter = CAEmitterLayer()
        emitter.frame = bounds
        switch spec.source {
        case .top:
            // Linia nad ekranem, szersza o zapas na przechył wiatru.
            emitter.emitterShape = .line
            emitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.maxY + 40)
            emitter.emitterSize = CGSize(width: bounds.width * 1.6, height: 1)
        case .area:
            emitter.emitterShape = .rectangle
            emitter.emitterMode = .surface
            emitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.midY)
            emitter.emitterSize = bounds.size
        }
        // Zwykłe nakładanie (nie dodawanie światła) — z obwódką cząsteczki są widoczne na jasnym i ciemnym tle.
        emitter.renderMode = .unordered

        let cell = CAEmitterCell()
        cell.contents = ParticleImages.image(for: spec.particle)
        cell.birthRate = spec.birthRate
        cell.lifetime = spec.lifetime
        cell.lifetimeRange = spec.lifetime * 0.15
        cell.velocity = spec.velocity
        cell.velocityRange = spec.velocityRange
        cell.emissionLongitude = spec.emissionLongitude
        cell.emissionRange = spec.emissionRange
        cell.xAcceleration = spec.xAcceleration
        cell.yAcceleration = spec.yAcceleration
        cell.scale = spec.scale
        cell.scaleRange = spec.scaleRange
        cell.spin = spec.spin
        cell.spinRange = spec.spinRange
        cell.color = CGColor(red: 1, green: 1, blue: 1, alpha: CGFloat(spec.alpha))
        cell.alphaRange = (spec.particle == .fogBlob || spec.particle == .glint) ? 0.03 : 0.2
        cell.name = "particle"
        emitter.emitterCells = [cell]
        // Start „z przeszłości”: Core Animation dosymulowuje cząsteczki, więc opady od razu wypełniają cały ekran
        // (zamiast schodzić od góry przez kilkadziesiąt sekund po każdym uruchomieniu i wybudzeniu).
        if spec.source == .top {
            emitter.beginTime = CACurrentMediaTime() - CFTimeInterval(spec.lifetime)
        }
        return emitter
    }

    /// Płynna zmiana parametrów istniejącej warstwy (siła opadów, wiatr) — bez restartu opadów.
    private func update(_ emitter: CAEmitterLayer, with spec: EmitterSpec) {
        let values: [(String, Any)] = [
            ("birthRate", spec.birthRate), ("velocity", spec.velocity), ("velocityRange", spec.velocityRange),
            ("lifetime", spec.lifetime), ("lifetimeRange", spec.lifetime * 0.15),
            ("emissionLongitude", spec.emissionLongitude), ("emissionRange", spec.emissionRange),
            ("xAcceleration", spec.xAcceleration), ("yAcceleration", spec.yAcceleration),
            ("color", CGColor(red: 1, green: 1, blue: 1, alpha: CGFloat(spec.alpha))),
        ]
        for (key, value) in values {
            emitter.setValue(value, forKeyPath: "emitterCells.particle.\(key)")
        }
    }

    // MARK: Błyskawice

    private func updateLightning(_ enabled: Bool) {
        lightningTimer?.invalidate()
        lightningTimer = nil
        guard enabled else { return }
        scheduleLightning()
    }

    private func scheduleLightning() {
        let delay = Double.random(in: 6...18)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.flash()
                self?.scheduleLightning()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        lightningTimer = timer
    }

    private func flash() {
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = [0, 0.32, 0.05, 0.22, 0]
        animation.keyTimes = [0, 0.08, 0.2, 0.3, 1]
        animation.duration = 0.6
        flashLayer.add(animation, forKey: "flash")
    }

    func stop() {
        apply(effect: .none, strength: 0, slant: 0)
    }
}
