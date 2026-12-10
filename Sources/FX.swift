import AVFoundation
import AudioToolbox
import CoreHaptics
import UIKit

/// Hardware effects. Every call is defensive: a device that lacks the feature
/// gets a silent no-op rather than a crash.
final class FX {
    static let shared = FX()

    // MARK: Haptics
    private var engine: CHHapticEngine?

    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = true
        engine?.resetHandler = { [weak self] in
            try? self?.engine?.start()
        }
        try? engine?.start()
    }

    func tap(intensity: Float = 0.8, sharpness: Float = 0.6) {
        if let engine {
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                ],
                relativeTime: 0
            )
            if let pattern = try? CHHapticPattern(events: [event], parameters: []),
               let player = try? engine.makePlayer(with: pattern) {
                try? player.start(atTime: 0)
            }
        } else {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
    }

    func rumble(intensity: Float = 1.0, duration: Double = 0.25) {
        guard let engine else {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            return
        }
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
            ],
            relativeTime: 0,
            duration: duration
        )
        if let pattern = try? CHHapticPattern(events: [event], parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: 0)
        }
    }

    // MARK: Sound (system sounds — no audio assets, no permissions)
    func blip() { AudioServicesPlaySystemSound(1104) }
    func collect() { AudioServicesPlaySystemSound(1057) }
    func hit() { AudioServicesPlaySystemSound(1520) }
    func over() { AudioServicesPlaySystemSound(1005) }

    // MARK: Torch
    private var torchDevice: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    }

    func torch(on: Bool, level: Float = 0.7) {
        guard let device = torchDevice, device.hasTorch else { return }
        guard (try? device.lockForConfiguration()) != nil else { return }
        if on {
            try? device.setTorchModeOn(level: max(0.05, min(level, 1.0)))
        } else {
            device.torchMode = .off
        }
        device.unlockForConfiguration()
    }

    func torchBlink(times: Int = 2) {
        guard let device = torchDevice, device.hasTorch else { return }
        for i in 0..<times {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.16) { [weak self] in
                self?.torch(on: true, level: 0.9)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { [weak self] in
                    self?.torch(on: false)
                }
            }
        }
    }

    // MARK: Device
    var batteryPercent: Int? {
        let level = UIDevice.current.batteryLevel
        guard level >= 0 else { return nil }
        return Int((level * 100).rounded())
    }

    var batteryState: String {
        switch UIDevice.current.batteryState {
        case .charging: return "charging"
        case .full: return "full"
        case .unplugged: return "battery"
        default: return "unknown"
        }
    }
}
