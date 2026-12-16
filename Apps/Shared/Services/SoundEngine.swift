import AVFoundation
import Foundation
import OverloadCore

#if os(watchOS)
import WatchKit
#endif

/// Plays Overload's original synthesized WAV sound effects paired with watchOS haptics.
/// Uses `.ambient` audio session category so playback automatically respects Silent Mode
/// and mixes cleanly with workout music or podcasts without interrupting them.
@MainActor
public final class SoundEngine {
    public static let soundEnabledDefaultsKey = "overload.soundEffectsEnabled.v1"

    private let userDefaults: UserDefaults
    private var players: [SoundEffectID: AVAudioPlayer] = [:]
    private var scheduledTasks: [Task<Void, Never>] = []
    private var lastPlayedEvent: (event: FeedbackEvent, at: Date)?
    private let suppressed: Bool

    /// Minimum interval before the exact same event can fire again, guarding against accidental double playback.
    private static let duplicateEventWindowSeconds: TimeInterval = 0.15

    public var isSoundEnabled: Bool {
        didSet {
            userDefaults.set(isSoundEnabled, forKey: Self.soundEnabledDefaultsKey)
        }
    }

    public init(userDefaults: UserDefaults = .standard, suppressed: Bool = false) {
        self.userDefaults = userDefaults
        self.suppressed = suppressed
        if userDefaults.object(forKey: Self.soundEnabledDefaultsKey) == nil {
            self.isSoundEnabled = true
        } else {
            self.isSoundEnabled = userDefaults.bool(forKey: Self.soundEnabledDefaultsKey)
        }
    }

    /// Plays the mapped audio cue (when sound is enabled) and watchOS haptic choreography for `event`.
    public func play(_ event: FeedbackEvent) {
        guard !suppressed else { return }
        playCue(FeedbackMapper.cue(for: event))
    }

    /// Plays a non-overlapping, time-staggered sequence of audio + haptic cues (e.g. ring close -> level up).
    public func play(_ sequence: [ScheduledFeedbackCue]) {
        guard !suppressed, !sequence.isEmpty else { return }
        cancelScheduledSequences()
        for step in sequence {
            if step.delaySeconds <= 0 {
                playCue(step.cue)
            } else {
                let delayMs = Int((step.delaySeconds * 1000).rounded())
                let cue = step.cue
                let task = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(delayMs))
                    guard !Task.isCancelled else { return }
                    self?.playCue(cue)
                }
                scheduledTasks.append(task)
            }
        }
    }

    private func cancelScheduledSequences() {
        for task in scheduledTasks {
            task.cancel()
        }
        scheduledTasks.removeAll()
    }

    private func playCue(_ cue: FeedbackCue) {
        let now = Date()
        if let last = lastPlayedEvent,
           last.event == cue.event,
           now.timeIntervalSince(last.at) < Self.duplicateEventWindowSeconds
        {
            return
        }
        lastPlayedEvent = (cue.event, now)

        let didPlayCustomAudio = isSoundEnabled && playSound(cue.sound, volume: cue.defaultVolume)
        playHaptics(for: cue, customSoundPlaying: didPlayCustomAudio)
    }

    @discardableResult
    public func playSound(_ sound: SoundEffectID, volume: Float = 0.8) -> Bool {
        guard !suppressed, isSoundEnabled else { return false }
        configureAudioSessionIfNeeded()

        guard let player = audioPlayer(for: sound) else { return false }
        player.volume = min(max(volume, 0), 1)
        player.currentTime = 0
        return player.play()
    }

    private func configureAudioSessionIfNeeded() {
        let session = AVAudioSession.sharedInstance()
        guard session.category != .ambient || !session.categoryOptions.contains(.mixWithOthers) else {
            return
        }
        // `.ambient` + `.mixWithOthers` (without `.duckOthers`) respects Silent Mode and mixes
        // politely during an active HKWorkoutSession without ducking or interrupting workout audio.
        try? session.setCategory(.ambient, options: [.mixWithOthers])
    }

    private func audioPlayer(for sound: SoundEffectID) -> AVAudioPlayer? {
        if let cached = players[sound] {
            return cached
        }
        let url = Bundle.main.url(forResource: sound.resourceName, withExtension: sound.fileExtension)
            ?? Bundle.main.url(forResource: sound.resourceName, withExtension: sound.fileExtension, subdirectory: "Sounds")
        guard let url, let player = try? AVAudioPlayer(contentsOf: url) else {
            return nil
        }
        player.prepareToPlay()
        players[sound] = player
        return player
    }

    private func playHaptics(for cue: FeedbackCue, customSoundPlaying: Bool) {
        #if os(watchOS)
        let resolved = cue.resolvedHaptics(customSoundPlaying: customSoundPlaying)
        WKInterfaceDevice.current().play(Self.wkHapticType(for: resolved.primary))
        if let secondary = resolved.secondary {
            let delayMs = Int((cue.secondaryHapticDelaySeconds * 1000).rounded())
            Task { @MainActor in
                if delayMs > 0 {
                    try? await Task.sleep(for: .milliseconds(delayMs))
                }
                WKInterfaceDevice.current().play(Self.wkHapticType(for: secondary))
            }
        }
        #endif
    }

    #if os(watchOS)
    private static func wkHapticType(for cue: HapticCue) -> WKHapticType {
        switch cue {
        case .notification: .notification
        case .directionUp: .directionUp
        case .directionDown: .directionDown
        case .success: .success
        case .failure: .failure
        case .retry: .retry
        case .start: .start
        case .stop: .stop
        case .click: .click
        }
    }
    #endif
}
