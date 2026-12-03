// Writes the sound a Yes answer makes: a soft tick, like a dial settling into place, then two bell notes a fifth
// apart, quiet and short. 44.1 kHz, 16-bit mono WAV.
//   swift scripts/make-sound.swift Dialed/Yes.wav
import Foundation

let rate = 44_100.0
let length = 0.42
var samples = [Double](repeating: 0, count: Int(rate * length))

/// Adds a bell-like note: a sine with a quieter octave, a 4 ms attack and an exponential decay.
func note(_ frequency: Double, at start: Double, decay: Double, gain: Double) {
    let first = Int(start * rate)
    for i in first..<samples.count {
        let t = Double(i - first) / rate
        let envelope = min(1, t / 0.004) * exp(-t / decay)
        let tone = sin(2 * .pi * frequency * t) + 0.25 * sin(2 * .pi * 2 * frequency * t)
        samples[i] += gain * envelope * tone
    }
}

/// Adds the tick: a 3 ms burst of a high sine, gone before the notes ring.
func tick(at start: Double) {
    let first = Int(start * rate)
    for i in first..<min(samples.count, first + Int(0.003 * rate)) {
        let t = Double(i - first) / rate
        samples[i] += 0.35 * exp(-t / 0.0008) * sin(2 * .pi * 4_000 * t)
    }
}

tick(at: 0)
note(1_318.51, at: 0.004, decay: 0.07, gain: 0.30)  // E6
note(1_975.53, at: 0.070, decay: 0.11, gain: 0.26)  // B6

// Fade the last 20 ms so the file ends in silence, then write 16-bit PCM.
let fade = Int(0.02 * rate)
for i in 0..<fade { samples[samples.count - 1 - i] *= Double(i) / Double(fade) }
let peak = samples.map(abs).max() ?? 1
let pcm = samples.map { Int16(($0 / peak * 0.7 * Double(Int16.max)).rounded()) }

var data = Data()
func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
let byteCount = pcm.count * 2
data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + byteCount)); data.append(contentsOf: Array("WAVE".utf8))
data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
append(UInt32(rate)); append(UInt32(rate * 2)); append(UInt16(2)); append(UInt16(16))
data.append(contentsOf: Array("data".utf8)); append(UInt32(byteCount))
pcm.forEach { append($0) }
try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
