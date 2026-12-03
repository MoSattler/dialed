import AVFoundation

/// The short chime a Yes answer plays with its click (Yes.wav, from scripts/make-sound.swift). It plays as ambient
/// sound: the silent switch mutes it, and it mixes with music instead of stopping it. Setting up and starting the
/// audio session can block, so both happen on a queue of their own, never on the main thread.
enum YesSound {
    private static let queue = DispatchQueue(label: "YesSound", qos: .userInteractive)
    /// Only touched on `queue`.
    nonisolated(unsafe) private static var player: AVAudioPlayer?

    /// Loads the sound ahead of the first Yes. Called once at launch.
    static func prepare() {
        queue.async {
            guard player == nil, let url = Bundle.main.url(forResource: "Yes", withExtension: "wav") else { return }
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            player = try? AVAudioPlayer(contentsOf: url)
            player?.volume = 0.6
            player?.prepareToPlay()
        }
    }

    static func play() {
        prepare()
        queue.async {
            player?.currentTime = 0
            player?.play()
        }
    }
}
