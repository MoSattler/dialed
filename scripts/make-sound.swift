// Writes the sound a Yes answer makes: two warm marimba notes a major third apart (C5, then E5), quick and round.
// 44.1 kHz, 16-bit mono WAV.
//   swift scripts/make-sound.swift Dialed/Yes.wav
import Foundation

let rate = 44_100.0
let length = 0.42
var samples = [Double](repeating: 0, count: Int(rate * length))

/// Adds a marimba-like note: the fundamental with a quick-fading 4th and 10th partial, as a struck wooden bar
/// has, and a 3 ms attack so it doesn't click.
func note(_ frequency: Double, at start: Double) {
    let partials: [(ratio: Double, gain: Double, decay: Double)] = [(1, 1, 0.16), (4, 0.12, 0.03), (10, 0.03, 0.01)]
    let first = Int(start * rate)
    for i in first..<samples.count {
        let t = Double(i - first) / rate
        let attack = min(1, t / 0.003)
        for partial in partials {
            samples[i] += attack * partial.gain * exp(-t / partial.decay) * sin(2 * .pi * frequency * partial.ratio * t)
        }
    }
}

note(523.25, at: 0)      // C5
note(659.25, at: 0.085)  // E5

// Fade the last 15 ms so the file ends in silence, then write 16-bit PCM.
let fade = Int(0.015 * rate)
for i in 0..<fade { samples[samples.count - 1 - i] *= Double(i) / Double(fade) }
let peak = samples.map(abs).max() ?? 1
let pcm = samples.map { Int16(($0 / peak * 0.6 * Double(Int16.max)).rounded()) }

var data = Data()
func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
let byteCount = pcm.count * 2
data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + byteCount)); data.append(contentsOf: Array("WAVE".utf8))
data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
append(UInt32(rate)); append(UInt32(rate * 2)); append(UInt16(2)); append(UInt16(16))
data.append(contentsOf: Array("data".utf8)); append(UInt32(byteCount))
pcm.forEach { append($0) }
try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
