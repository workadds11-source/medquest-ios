import AVFoundation
import Foundation

/// Generated tones (no bundled audio assets).
final class SoundPlayer {
    static let shared = SoundPlayer()
    private var player: AVAudioPlayer?
    func play(correct: Bool, enabled: Bool) {
        guard enabled else { return }
        let notes: [Double] = correct ? [659.25, 880.0] : [220.0, 164.81]
        let data = Self.wav(notes: notes, noteDuration: 0.14)
        player = try? AVAudioPlayer(data: data)
        player?.play()
    }
    func playFanfare(enabled: Bool) {
        guard enabled else { return }
        let data = Self.wav(notes: [523.25, 659.25, 783.99, 1046.5], noteDuration: 0.13)
        player = try? AVAudioPlayer(data: data)
        player?.play()
    }
    private static func wav(notes: [Double], noteDuration: Double) -> Data {
        let sampleRate = 22050
        var samples: [Int16] = []
        for freq in notes {
            let count = Int(Double(sampleRate) * noteDuration)
            for i in 0..<count {
                let t = Double(i) / Double(sampleRate)
                let envelope = 1.0 - Double(i) / Double(count)
                let v = sin(2 * Double.pi * freq * t) * envelope * 0.5
                samples.append(Int16(v * Double(Int16.max)))
            }
        }
        var data = Data()
        let byteCount = samples.count * 2
        func append32(_ v: UInt32) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 4)) }
        func append16(_ v: UInt16) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 2)) }
        data.append("RIFF".data(using: .ascii)!); append32(UInt32(36 + byteCount))
        data.append("WAVEfmt ".data(using: .ascii)!); append32(16); append16(1); append16(1)
        append32(UInt32(sampleRate)); append32(UInt32(sampleRate * 2)); append16(2); append16(16)
        data.append("data".data(using: .ascii)!); append32(UInt32(byteCount))
        for s in samples { var x = s.littleEndian; data.append(Data(bytes: &x, count: 2)) }
        return data
    }
}
