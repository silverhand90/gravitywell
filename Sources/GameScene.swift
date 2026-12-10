import CoreMotion
import SpriteKit
import UIKit

/// GRAVITY WELL — tilt-steered survival game.
/// Touch, motion, haptics, torch, sound and battery readout, all on-device,
/// no assets, no network.
final class GameScene: SKScene {

    // Motion
    private let motion = CMMotionManager()
    private var steer = CGVector.zero

    // Entities
    private let halo = SKShapeNode(circleOfRadius: 34)
    private let player = SKShapeNode(circleOfRadius: 15)
    private var motes: [SKShapeNode] = []
    private var shards: [SKShapeNode] = []
    private var shardSpeeds: [CGFloat] = []

    // State
    private var velocity = CGVector.zero
    private var lastUpdate: TimeInterval = 0
    private var shardClock: TimeInterval = 0
    private var moteClock: TimeInterval = 0
    private var difficulty: CGFloat = 0
    private var score = 0
    private var lives = 3
    private var running = true
    private var unlocked = true
    private var lastPulse: TimeInterval = 0

    // HUD
    private let scoreLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private let livesLabel = SKLabelNode(fontNamed: "Menlo")
    private let deviceLabel = SKLabelNode(fontNamed: "Menlo")
    private let hintLabel = SKLabelNode(fontNamed: "Menlo")
    private var overlay: SKNode?

    private let haloColor = UIColor(red: 0.42, green: 0.86, blue: 1.0, alpha: 1.0)
    private let moteColor = UIColor(red: 0.55, green: 1.0, blue: 0.78, alpha: 1.0)
    private let shardColor = UIColor(red: 1.0, green: 0.32, blue: 0.42, alpha: 1.0)

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(red: 0.012, green: 0.014, blue: 0.030, alpha: 1.0)
        view.isMultipleTouchEnabled = true
        buildWorld()
        buildHUD()
        startMotion()
        FX.shared.tap(intensity: 0.5, sharpness: 0.4)
    }

    private func buildWorld() {
        let well = SKShapeNode(circleOfRadius: 120)
        well.strokeColor = UIColor(white: 1.0, alpha: 0.06)
        well.fillColor = .clear
        well.lineWidth = 1.0
        well.position = CGPoint(x: size.width / 2, y: size.height / 2)
        well.name = "well"
        addChild(well)

        halo.strokeColor = haloColor.withAlphaComponent(0.55)
        halo.fillColor = haloColor.withAlphaComponent(0.06)
        halo.lineWidth = 1.2
        halo.glowWidth = 8
        halo.position = CGPoint(x: size.width / 2, y: size.height / 2)
        addChild(halo)

        player.fillColor = .white
        player.strokeColor = haloColor
        player.lineWidth = 1.5
        player.glowWidth = 6
        player.position = halo.position
        addChild(player)
    }

    private func buildHUD() {
        scoreLabel.fontSize = 26
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .left
        scoreLabel.verticalAlignmentMode = .top
        scoreLabel.position = CGPoint(x: 24, y: size.height - 60)
        scoreLabel.text = "0"
        addChild(scoreLabel)

        livesLabel.fontSize = 13
        livesLabel.fontColor = UIColor(white: 1.0, alpha: 0.55)
        livesLabel.horizontalAlignmentMode = .right
        livesLabel.verticalAlignmentMode = .top
        livesLabel.position = CGPoint(x: size.width - 24, y: size.height - 64)
        addChild(livesLabel)

        deviceLabel.fontSize = 9
        deviceLabel.fontColor = UIColor(white: 1.0, alpha: 0.30)
        deviceLabel.horizontalAlignmentMode = .left
        deviceLabel.position = CGPoint(x: 24, y: 28)
        addChild(deviceLabel)

        hintLabel.fontSize = 9
        hintLabel.fontColor = UIColor(white: 1.0, alpha: 0.22)
        hintLabel.horizontalAlignmentMode = .center
        hintLabel.position = CGPoint(x: size.width / 2, y: 52)
        hintLabel.text = "tilt to steer · tap to pulse"
        addChild(hintLabel)

        refreshHUD()
    }

    private func refreshHUD() {
        livesLabel.text = String(repeating: "● ", count: max(lives, 0))
        if let battery = FX.shared.batteryPercent {
            deviceLabel.text = "\(FX.shared.batteryState.uppercased()) \(battery)%"
        } else {
            deviceLabel.text = "DEVICE READY"
        }
    }

    private func startMotion() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 60.0
        motion.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let roll = CGFloat(data.attitude.roll)
            let pitch = CGFloat(data.attitude.pitch)
            let deadzone: CGFloat = 0.03
            func shaped(_ v: CGFloat) -> CGFloat {
                let clamped = max(-0.7, min(0.7, v))
                if abs(clamped) < deadzone { return 0 }
                return (clamped - (clamped > 0 ? deadzone : -deadzone)) / (0.7 - deadzone)
            }
            self.steer = CGVector(dx: shaped(roll), dy: -shaped(pitch))
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        scoreLabel.position = CGPoint(x: 24, y: size.height - 60)
        livesLabel.position = CGPoint(x: size.width - 24, y: size.height - 64)
        hintLabel.position = CGPoint(x: size.width / 2, y: 52)
        if let well = childNode(withName: "well") {
            well.position = CGPoint(x: size.width / 2, y: size.height / 2)
        }
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        guard running else { return }
        if lastUpdate == 0 { lastUpdate = currentTime }
        var dt = CGFloat(currentTime - lastUpdate)
        lastUpdate = currentTime
        if dt > 0.05 { dt = 0.05 }
        difficulty = min(3.2, difficulty + dt * 0.06)

        stepPlayer(dt, time: CGFloat(currentTime))
        stepSpawns(dt)
        stepShards(dt)
        collectMotes()
    }

    private func stepPlayer(_ dt: CGFloat, time: CGFloat) {
        let accel: CGFloat = 1450
        velocity.dx += steer.dx * accel * dt
        velocity.dy += steer.dy * accel * dt

        let damping = pow(0.90, dt * 60)
        velocity.dx *= damping
        velocity.dy *= damping

        let speed = (velocity.dx * velocity.dx + velocity.dy * velocity.dy).squareRoot()
        let maxSpeed: CGFloat = 620
        if speed > maxSpeed {
            velocity.dx = velocity.dx / speed * maxSpeed
            velocity.dy = velocity.dy / speed * maxSpeed
        }

        var p = player.position
        p.x += velocity.dx * dt
        p.y += velocity.dy * dt

        let margin: CGFloat = 18
        if p.x < margin { p.x = margin; velocity.dx = abs(velocity.dx) * 0.55 }
        if p.x > size.width - margin { p.x = size.width - margin; velocity.dx = -abs(velocity.dx) * 0.55 }
        if p.y < margin + 70 { p.y = margin + 70; velocity.dy = abs(velocity.dy) * 0.55 }
        if p.y > size.height - margin { p.y = size.height - margin; velocity.dy = -abs(velocity.dy) * 0.55 }

        player.position = p
        halo.position = p
        halo.alpha = 0.55 + 0.25 * sin(time * 4.0)
    }

    private func stepSpawns(_ dt: CGFloat) {
        shardClock += TimeInterval(dt)
        moteClock += TimeInterval(dt)

        let shardInterval = TimeInterval(max(0.30, 1.05 - difficulty * 0.18))
        if shardClock >= shardInterval {
            shardClock = 0
            spawnShard()
        }
        if moteClock >= 1.5, motes.count < 7 {
            moteClock = 0
            spawnMote()
        }

        hudClock += TimeInterval(dt)
        if hudClock >= 2.0 {
            hudClock = 0
            refreshHUD()
        }
    }

    private var hudClock: TimeInterval = 0

    private func stepShards(_ dt: CGFloat) {
        for (i, shard) in shards.enumerated().reversed() {
            let speed = i < shardSpeeds.count ? shardSpeeds[i] : 120
            let dir = CGVector(dx: CGFloat(shard.userData?["vx"] as? Double ?? 0),
                               dy: CGFloat(shard.userData?["vy"] as? Double ?? 0))
            shard.position = CGPoint(x: shard.position.x + dir.dx * speed * dt,
                                     y: shard.position.y + dir.dy * speed * dt)

            let dx = shard.position.x - player.position.x
            let dy = shard.position.y - player.position.y
            if (dx * dx + dy * dy).squareRoot() < 26 {
                shard.removeFromParent()
                shards.remove(at: i)
                if i < shardSpeeds.count { shardSpeeds.remove(at: i) }
                takeHit()
                return
            }

            if shard.position.x < -60 || shard.position.x > size.width + 60 ||
                shard.position.y < -60 || shard.position.y > size.height + 60 {
                shard.removeFromParent()
                shards.remove(at: i)
                if i < shardSpeeds.count { shardSpeeds.remove(at: i) }
            }
        }
    }

    private func collectMotes() {
        for (i, mote) in motes.enumerated().reversed() {
            let dx = mote.position.x - player.position.x
            let dy = mote.position.y - player.position.y
            if (dx * dx + dy * dy).squareRoot() < 30 {
                mote.removeFromParent()
                motes.remove(at: i)
                score += 10
                scoreLabel.text = "\(score)"
                FX.shared.collect()
                FX.shared.tap(intensity: 0.3, sharpness: 0.9)
                mote.run(.sequence([.scale(to: 2.2, duration: 0.08), .fadeOut(withDuration: 0.05), .removeFromParent()]))
            }
        }
    }

    // MARK: - Spawning

    private func edgePoint() -> CGPoint {
        switch Int.random(in: 0..<4) {
        case 0: return CGPoint(x: -20, y: CGFloat.random(in: 80...size.height - 80))
        case 1: return CGPoint(x: size.width + 20, y: CGFloat.random(in: 80...size.height - 80))
        case 2: return CGPoint(x: CGFloat.random(in: 0...size.width), y: size.height + 20)
        default: return CGPoint(x: CGFloat.random(in: 0...size.width), y: 60)
        }
    }

    private func spawnShard() {
        let shard = SKShapeNode(circleOfRadius: CGFloat.random(in: 9...15))
        shard.fillColor = shardColor.withAlphaComponent(0.85)
        shard.strokeColor = shardColor
        shard.lineWidth = 1
        shard.glowWidth = 4
        shard.position = edgePoint()

        let target = CGPoint(x: CGFloat.random(in: size.width * 0.15...size.width * 0.85),
                             y: CGFloat.random(in: size.height * 0.2...size.height * 0.8))
        let dx = target.x - shard.position.x
        let dy = target.y - shard.position.y
        let len = max(1, (dx * dx + dy * dy).squareRoot())
        shard.userData = ["vx": Double(dx / len), "vy": Double(dy / len)]

        shards.append(shard)
        shardSpeeds.append(CGFloat.random(in: 90...170) + difficulty * 26)
        addChild(shard)
        shard.run(.repeatForever(.sequence([.fadeAlpha(to: 0.55, duration: 0.35),
                                            .fadeAlpha(to: 0.95, duration: 0.35)])))
    }

    private func spawnMote() {
        let mote = SKShapeNode(circleOfRadius: 7)
        mote.fillColor = moteColor.withAlphaComponent(0.9)
        mote.strokeColor = moteColor
        mote.lineWidth = 1
        mote.glowWidth = 6
        mote.position = CGPoint(x: CGFloat.random(in: 40...max(60, size.width - 40)),
                                y: CGFloat.random(in: 110...max(140, size.height - 110)))
        motes.append(mote)
        addChild(mote)
        mote.run(.repeatForever(.sequence([.scale(to: 1.25, duration: 0.5),
                                           .scale(to: 0.85, duration: 0.5)])))
    }

    // MARK: - Interaction

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if !running {
            restart()
            return
        }
        guard let touch = touches.first else { return }
        let uptime = CACurrentMediaTime()
        if uptime - lastPulse < 0.30 { return }
        lastPulse = uptime
        pulse(at: touch.location(in: self))
    }

    private func pulse(at point: CGPoint) {
        FX.shared.tap(intensity: 1.0, sharpness: 0.8)
        FX.shared.blip()

        let ring = SKShapeNode(circleOfRadius: 18)
        ring.strokeColor = haloColor
        ring.lineWidth = 2
        ring.fillColor = .clear
        ring.position = point
        addChild(ring)
        ring.run(.sequence([
            .group([.scale(to: 7.0, duration: 0.35), .fadeOut(withDuration: 0.35)]),
            .removeFromParent(),
        ]))

        for (i, shard) in shards.enumerated().reversed() {
            let dx = shard.position.x - point.x
            let dy = shard.position.y - point.y
            let dist = max(1, (dx * dx + dy * dy).squareRoot())
            if dist < 170 {
                shard.userData = ["vx": Double(dx / dist), "vy": Double(dy / dist)]
                if i < shardSpeeds.count { shardSpeeds[i] += 60 }
            }
        }

        score += 1
        scoreLabel.text = "\(score)"
    }

    private func takeHit() {
        lives -= 1
        refreshHUD()
        FX.shared.rumble(intensity: 1.0, duration: 0.22)
        FX.shared.hit()
        FX.shared.torchBlink(times: 2)

        let flash = SKShapeNode(rectOf: size)
        flash.position = CGPoint(x: size.width / 2, y: size.height / 2)
        flash.fillColor = UIColor.white.withAlphaComponent(0.55)
        flash.strokeColor = .clear
        flash.zPosition = 100
        addChild(flash)
        flash.run(.sequence([.fadeOut(withDuration: 0.28), .removeFromParent()]))

        player.run(.sequence([
            .scale(to: 1.6, duration: 0.06),
            .scale(to: 1.0, duration: 0.12),
        ]))

        if lives <= 0 { gameOver() }
    }

    private func gameOver() {
        running = false
        FX.shared.torch(on: false)
        FX.shared.over()
        player.isHidden = true
        halo.isHidden = true

        let box = SKNode()
        box.zPosition = 200

        let title = SKLabelNode(fontNamed: "Menlo-Bold")
        title.text = "FIELD COLLAPSED"
        title.fontSize = 20
        title.fontColor = shardColor
        title.position = CGPoint(x: size.width / 2, y: size.height / 2 + 40)
        box.addChild(title)

        let final = SKLabelNode(fontNamed: "Menlo")
        final.text = "score \(score)"
        final.fontSize = 15
        final.fontColor = UIColor(white: 1.0, alpha: 0.75)
        final.position = CGPoint(x: size.width / 2, y: size.height / 2 + 8)
        box.addChild(final)

        let again = SKLabelNode(fontNamed: "Menlo")
        again.text = "tap to run again"
        again.fontSize = 11
        again.fontColor = haloColor
        again.position = CGPoint(x: size.width / 2, y: size.height / 2 - 34)
        again.run(.repeatForever(.sequence([.fadeAlpha(to: 0.35, duration: 0.7),
                                            .fadeAlpha(to: 1.0, duration: 0.7)])))
        box.addChild(again)

        addChild(box)
        overlay = box
    }

    private func restart() {
        overlay?.removeFromParent()
        overlay = nil
        for shard in shards { shard.removeFromParent() }
        for mote in motes { mote.removeFromParent() }
        shards.removeAll()
        shardSpeeds.removeAll()
        motes.removeAll()

        score = 0
        lives = 3
        difficulty = 0
        velocity = .zero
        shardClock = 0
        moteClock = 0
        lastUpdate = 0
        running = true
        player.isHidden = false
        halo.isHidden = false
        player.position = CGPoint(x: size.width / 2, y: size.height / 2)
        halo.position = player.position
        scoreLabel.text = "0"
        refreshHUD()
        FX.shared.tap(intensity: 0.6, sharpness: 0.5)
    }
}
