// Zen mode (Settings › Zen mode): calming photos at a slower pace, with
// calming sound if you like. What it picks follows the research summed up
// in the pull request that added it:
//
// - Photos: water (lakes, sea, waterfalls), greenery and wide views, in
//   soft light. Scenes with water are rated the most restorative (White et
//   al. 2010); nature scenes speed stress recovery (Ulrich et al. 1991).
//   Photos whose average colour is very dark or a loud red or magenta are
//   skipped, using the colour Unsplash already sends (no extra requests).
// - Pace: at least 30 seconds a photo, a long cross-fade and a gentler drift.
// - Sound: made on the Mac as it plays, so there are no recordings or music
//   to license. Waves roll in about six times a minute, the pace of slow,
//   calming breathing (about 0.1 Hz); the soft tones move at 60 beats a
//   minute or slower (Bernardi et al. 2006: slow tempo slows breathing and
//   heart rate).
//
// Zen mode uses its own categories in place of the ones chosen in Settings,
// still one Unsplash request per 30 photos.

import AppKit
import AVFoundation

enum ZenSound: String, CaseIterable {
    case off, ocean, rain, birds, tones, lofi

    var title: String {
        switch self {
        case .off: return "No sound"
        case .ocean: return "Ocean waves"
        case .rain: return "Gentle rain"
        case .birds: return "Birdsong"
        case .tones: return "Soft tones"
        case .lofi: return "Lo-fi beats"
        }
    }
}

enum Zen {
    static let changed = Notification.Name("NatureFramesZenChanged")

    /// The calming categories: water, greenery, wide views, soft light.
    /// Each is an Unsplash search, like the viewer's own categories.
    static let categories = [
        "calm lake", "misty forest", "ocean shore", "waterfall", "green meadow", "mountain valley",
    ].map { Settings.searchPrefix + $0 }

    /// Seconds on each photo: the chosen time, but never less than 30.
    static let minimumSeconds: Double = 30
    /// The cross-fade between photos, slower than usual.
    static let fadeSeconds: Double = 4

    /// False for a photo that isn't calming enough: very dark on average
    /// (night scenes) or a loud red or magenta, judged by the average colour
    /// Unsplash sends with every photo.
    static func suits(_ photo: UPhoto) -> Bool {
        guard let hex = photo.json["color"] as? String, let c = color(hex) else { return true }
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: nil)
        if b < 0.12 { return false }
        let deg = h * 360
        if s > 0.5 && b > 0.3 && (deg < 25 || deg > 290) { return false }
        return true
    }

    private static func color(_ hex: String) -> NSColor? {
        let t = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard t.count == 6, let v = UInt32(t, radix: 16) else { return nil }
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                       blue: CGFloat(v & 0xff) / 255, alpha: 1)
    }
}

/// Plays the Zen sound, made on the Mac as it plays (nothing is downloaded
/// or bundled). One player for the whole app, whatever the number of displays.
final class ZenAudio {
    static let shared = ZenAudio()

    private var engine: AVAudioEngine?
    private var synth: ZenSynth?
    private var stopWork: DispatchWorkItem?

    private init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: Zen.changed, object: nil, queue: .main) { [weak self] _ in self?.update() }
        nc.addObserver(forName: Bedtime.changed, object: nil, queue: .main) { [weak self] _ in self?.update() }
    }

    /// Starts, changes or stops the sound to match Settings (and stays quiet
    /// during the sleep hours).
    func update() {
        let s = Settings.shared
        let sound = (s.zenMode || s.soundOutsideZen) && !Bedtime.shared.asleep ? s.zenSound : .off
        guard sound != .off else { return stop() }
        stopWork?.cancel()
        stopWork = nil
        if let synth, engine?.isRunning == true {
            synth.sound = sound
            synth.targetGain = Float(s.zenVolume)
            return
        }
        start(sound)
    }

    private func start(_ sound: ZenSound) {
        let engine = AVAudioEngine()
        let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        guard rate > 0, let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return }
        let synth = ZenSynth(sampleRate: Float(rate))
        synth.sound = sound
        synth.targetGain = Float(Settings.shared.zenVolume)
        let node = AVAudioSourceNode(format: format) { _, _, frames, buffers in
            synth.render(frames: Int(frames), buffers: UnsafeMutableAudioBufferListPointer(buffers))
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        do {
            try engine.start()
        } catch {
            return   // no audio output; the photos carry on
        }
        self.engine = engine
        self.synth = synth
    }

    /// Fades out, then stops.
    func stop(fade: TimeInterval = 1.5) {
        guard let synth, stopWork == nil else { return }
        synth.targetGain = 0
        let w = DispatchWorkItem { [weak self] in
            self?.engine?.stop()
            self?.engine = nil
            self?.synth = nil
            self?.stopWork = nil
        }
        stopWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + fade, execute: w)
    }
}

/// The sound itself, worked out sample by sample on the audio thread.
/// All its memory is set aside in advance, so nothing is allocated while
/// playing (which could make the sound stutter).
final class ZenSynth {
    var sound: ZenSound = .ocean
    /// The volume to glide to (0 to 1): fades in at the start, out at the end.
    var targetGain: Float = 0

    private let sr: Float
    private var gain: Float = 0
    private let gainStep: Float
    private var rng: UInt32 = 0x9e3779b9

    /// Per-channel state (left, right), in one block of memory.
    private let mem: UnsafeMutablePointer<Float>
    private static let slots = 32
    // Where each kind of state sits in `mem`: pink noise takes 7 per channel.
    private let pinkAt = 0, brownAt = 14, lowpassAt = 16, foamAt = 18, hpInAt = 20, hpOutAt = 22,
                dropAt = 24, dropToneAt = 26, bedAt = 28

    // Ocean: one wave about every 10 seconds (six a minute).
    private var wavePhase: Float = 0
    private var waveLength: Float = 10

    // Soft tones: a few slow bell-like notes over a quiet drone.
    private static let voiceCount = 8
    private let vFreq, vPhase, vLevel, vPan: UnsafeMutablePointer<Float>
    private let vAttack: UnsafeMutablePointer<Bool>
    private var beat = 0
    private let beatLength: Int
    private var drone: (Float, Float, Float) = (0, 0, 0)
    private var breath: Float = 0
    private let echoL, echoR: UnsafeMutablePointer<Float>
    private let echoCount: Int
    private var echoAt = 0
    /// D major pentatonic, low and middle notes (Hz).
    private let scale: [Float] = [146.83, 164.81, 185.00, 220.00, 246.94, 293.66, 329.63, 369.99, 440.00]

    init(sampleRate: Float) {
        sr = sampleRate
        gainStep = 1 / (sampleRate * 5)        // about 5 seconds to fade in fully
        beatLength = Int(sampleRate)          // 60 beats a minute
        func zeros(_ n: Int) -> UnsafeMutablePointer<Float> {
            let p = UnsafeMutablePointer<Float>.allocate(capacity: n)
            p.initialize(repeating: 0, count: n)
            return p
        }
        mem = zeros(Self.slots)
        vFreq = zeros(Self.voiceCount); vPhase = zeros(Self.voiceCount)
        vLevel = zeros(Self.voiceCount); vPan = zeros(Self.voiceCount)
        vAttack = .allocate(capacity: Self.voiceCount)
        vAttack.initialize(repeating: false, count: Self.voiceCount)
        echoCount = Int(sampleRate * 0.75)
        echoL = zeros(echoCount); echoR = zeros(echoCount)
        func ints(_ n: Int) -> UnsafeMutablePointer<Int> {
            let p = UnsafeMutablePointer<Int>.allocate(capacity: n)
            p.initialize(repeating: 0, count: n)
            return p
        }
        let n = Self.birdCount
        bKind = ints(n); bNote = ints(n); bNotes = ints(n)
        bT = zeros(n); bNoteLen = zeros(n); bGapLen = zeros(n); bF0 = zeros(n); bF1 = zeros(n)
        bBase = zeros(n); bPhase = zeros(n); bLevel = zeros(n); bPan = zeros(n); bVib = zeros(n)
        beatLen = sampleRate * 60 / 72
        epFreq = zeros(Self.epCount); epPhase = zeros(Self.epCount)
        epLevel = zeros(Self.epCount); epPan = zeros(Self.epCount)
        nextCall = sampleRate * 1.5
    }

    deinit {
        for p in [mem, vFreq, vPhase, vLevel, vPan, echoL, echoR,
                  bT, bNoteLen, bGapLen, bF0, bF1, bBase, bPhase, bLevel, bPan, bVib,
                  epFreq, epPhase, epLevel, epPan] { p.deallocate() }
        vAttack.deallocate()
        for p in [bKind, bNote, bNotes] { p.deallocate() }
    }

    // Birdsong: up to four birds calling at once, each call a few chirps,
    // a short whistled phrase or a trill, over a soft breeze.
    private static let birdCount = 4
    private let bKind, bNote, bNotes: UnsafeMutablePointer<Int>   // bNotes 0 = silent
    private let bT, bNoteLen, bGapLen, bF0, bF1, bBase, bPhase, bLevel, bPan, bVib: UnsafeMutablePointer<Float>
    private var nextCall: Float = 0
    private var breeze: Float = 0

    // Lo-fi beats: 72 beats a minute, a soft swung beat, warm electric-piano
    // chords (ii, V, I, vi), a round bass, and a little vinyl crackle.
    private let beatLen: Float
    private var lofiT = 0
    private var lofiBar = 0
    private static let epCount = 10
    private let epFreq, epPhase, epLevel, epPan: UnsafeMutablePointer<Float>
    private var epNext = 0
    private var wobble: Float = 0
    private var kickPhase: Float = 0, kickEnv: Float = 0, kickPitch: Float = 0
    private var snareEnv: Float = 0, snareTone: Float = 0, snareTonePhase: Float = 0, snareHP: (Float, Float) = (0, 0)
    private var hatEnv: Float = 0, hatHP: (Float, Float) = (0, 0)
    private var bassFreq: Float = 0, bassPhase: Float = 0, bassEnv: Float = 0
    private var crackle: Float = 0
    private var warm: (Float, Float) = (0, 0)
    /// Dm9, G13, Cmaj9, Am9: five notes each (Hz), and their bass notes.
    private let chords: [Float] = [146.83, 174.61, 220.00, 261.63, 329.63,
                                   174.61, 246.94, 329.63, 440.00, 493.88,
                                   164.81, 196.00, 246.94, 293.66, 392.00,
                                   196.00, 261.63, 329.63, 392.00, 493.88]
    private let basses: [Float] = [73.42, 98.00, 65.41, 110.00]

    private func white() -> Float {
        rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5
        return Float(rng) / Float(UInt32.max) * 2 - 1
    }

    private func random() -> Float { (white() + 1) / 2 }

    /// Pink noise (Paul Kellet's filter): softer than white, like wind or surf.
    private func pinkNoise(_ ch: Int) -> Float {
        let w = white()
        let b = mem + pinkAt + ch * 7
        b[0] = 0.99886 * b[0] + w * 0.0555179
        b[1] = 0.99332 * b[1] + w * 0.0750759
        b[2] = 0.96900 * b[2] + w * 0.1538520
        b[3] = 0.86650 * b[3] + w * 0.3104856
        b[4] = 0.55000 * b[4] + w * 0.5329522
        b[5] = -0.7616 * b[5] - w * 0.0168980
        let out = b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + w * 0.5362
        b[6] = w * 0.115926
        return out * 0.11
    }

    /// Brown noise: deeper still, a low rumble.
    private func brownNoise(_ ch: Int) -> Float {
        let b = mem + brownAt + ch
        b.pointee = (b.pointee + 0.02 * white()) / 1.02
        return b.pointee * 3.5
    }

    func render(frames: Int, buffers: UnsafeMutableAudioBufferListPointer) {
        guard buffers.count >= 2,
              let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
              let right = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return }
        let target = min(max(targetGain, 0), 1)
        let current = sound
        for i in 0..<frames {
            // Glide toward the chosen volume (a slow fade in, a quicker one out).
            if gain < target { gain = min(target, gain + gainStep) }
            else if gain > target { gain = max(target, gain - gainStep * 2.5) }
            var l: Float = 0, r: Float = 0
            switch current {
            case .ocean: (l, r) = ocean(); l *= 2.6; r *= 2.6
            case .rain: (l, r) = rain(); l *= 3.4; r *= 3.4
            case .tones: (l, r) = tones(); l *= 3; r *= 3
            case .birds: (l, r) = birds(); l *= 2.4; r *= 2.4
            case .lofi: (l, r) = lofi(); l *= 2.2; r *= 2.2
            case .off: break
            }
            // Volume on a curve that feels even; tanh rounds off any peak
            // instead of letting it crackle.
            let g = gain * gain
            left[i] = tanhf(l * g)
            right[i] = tanhf(r * g)
        }
    }

    /// A swell that builds, breaks and draws back, about six times a minute.
    private func ocean() -> (Float, Float) {
        wavePhase += 1 / (waveLength * sr)
        if wavePhase >= 1 {
            wavePhase -= 1
            waveLength = 8.5 + random() * 3   // each wave a little different
        }
        // Rises over the first 45%, falls away over the rest.
        let p = wavePhase
        let swell = p < 0.45 ? sinf(p / 0.45 * .pi / 2) : cosf((p - 0.45) / 0.55 * .pi / 2)
        let level = 0.12 + 0.88 * swell * swell
        // Brighter as the wave breaks, darker as it draws back.
        let cutoff = 250 + 1500 * swell * swell
        let a = 1 - expf(-2 * .pi * cutoff / sr)
        var out: (Float, Float) = (0, 0)
        for ch in 0..<2 {
            let noise = brownNoise(ch) * 0.6 + pinkNoise(ch) * 0.5
            let lp = mem + lowpassAt + ch, foam = mem + foamAt + ch
            lp.pointee += a * (noise - lp.pointee)
            // A little hiss of foam at the top of the wave.
            let hiss = pinkNoise(ch)
            foam.pointee += 0.3 * (hiss - foam.pointee)
            let v = lp.pointee * level * 0.9 + (hiss - foam.pointee) * swell * swell * swell * 0.12
            if ch == 0 { out.0 = v } else { out.1 = v }
        }
        // The waves wash slowly from one side to the other.
        let pan = 0.5 + 0.15 * sinf(wavePhase * 2 * .pi)
        return (out.0 * (1.2 - pan), out.1 * (0.2 + pan))
    }

    /// A soft, steady hush with light drops here and there.
    private func rain() -> (Float, Float) {
        var out: (Float, Float) = (0, 0)
        for ch in 0..<2 {
            // The hush: pink noise without its rumble, softened a little.
            let n = pinkNoise(ch)
            let hpIn = mem + hpInAt + ch, hpOut = mem + hpOutAt + ch, bed = mem + bedAt + ch
            hpOut.pointee = 0.97 * (hpOut.pointee + n - hpIn.pointee)
            hpIn.pointee = n
            bed.pointee += 0.35 * (hpOut.pointee - bed.pointee)
            // About 25 drops a second on each side, each a tiny tap that dies away.
            let drop = mem + dropAt + ch, tone = mem + dropToneAt + ch
            if random() < 25 / sr { drop.pointee = 0.05 + random() * 0.25 }
            drop.pointee *= 0.9965
            tone.pointee += 0.5 * (white() - tone.pointee)
            let v = bed.pointee * 0.55 + tone.pointee * drop.pointee * 0.35
            if ch == 0 { out.0 = v } else { out.1 = v }
        }
        return out
    }

    /// Slow notes from a five-note scale, at most one a second, over a low
    /// drone that swells and fades about six times a minute.
    private func tones() -> (Float, Float) {
        beat += 1
        if beat >= beatLength {
            beat = 0
            if random() < 0.32 {
                for i in 0..<Self.voiceCount where vLevel[i] < 0.002 && !vAttack[i] {
                    vFreq[i] = scale[min(scale.count - 1, Int(random() * Float(scale.count)))]
                    vPhase[i] = 0
                    vLevel[i] = 0
                    vAttack[i] = true
                    vPan[i] = 0.25 + random() * 0.5
                    break
                }
            }
        }
        var l: Float = 0, r: Float = 0
        for i in 0..<Self.voiceCount where vLevel[i] > 0.0001 || vAttack[i] {
            if vAttack[i] {
                vLevel[i] += 1 / (sr * 1.2)                   // swells in over a second or so
                if vLevel[i] >= 1 { vLevel[i] = 1; vAttack[i] = false }
            } else {
                vLevel[i] *= 1 - 1 / (sr * 2.2)               // then rings away over several seconds
            }
            vPhase[i] += vFreq[i] / sr
            if vPhase[i] >= 1 { vPhase[i] -= 1 }
            let x = vPhase[i] * 2 * .pi
            let s = (sinf(x) + 0.18 * sinf(2 * x) + 0.05 * sinf(3 * x)) * vLevel[i] * 0.16
            l += s * (1 - vPan[i])
            r += s * vPan[i]
        }
        // The drone: D, A and D, low and quiet, breathing at 0.1 Hz.
        breath += 0.1 / sr
        if breath >= 1 { breath -= 1 }
        let swell = 0.55 + 0.45 * sinf(breath * 2 * .pi)
        drone.0 += 73.42 / sr; if drone.0 >= 1 { drone.0 -= 1 }
        drone.1 += 110.0 / sr; if drone.1 >= 1 { drone.1 -= 1 }
        drone.2 += 146.83 / sr; if drone.2 >= 1 { drone.2 -= 1 }
        let d = (sinf(drone.0 * 2 * .pi) * 0.07 + sinf(drone.1 * 2 * .pi) * 0.045
                 + sinf(drone.2 * 2 * .pi) * 0.02) * swell
        // A soft echo, so the notes seem to sit in a room.
        let el = echoL[echoAt], er = echoR[echoAt]
        echoL[echoAt] = l + er * 0.38
        echoR[echoAt] = r + el * 0.38
        echoAt += 1
        if echoAt == echoCount { echoAt = 0 }
        let bed = brownNoise(0) * 0.04
        return (l + el * 0.45 + d + bed, r + er * 0.45 + d + bed)
    }

    // MARK: Birdsong

    /// The next note of a bird's call: its length, the gap after it, and
    /// the pitch it slides from and to.
    private func startNote(_ i: Int) {
        switch bKind[i] {
        case 0:   // chirps: quick, high, falling
            bNoteLen[i] = sr * (0.05 + random() * 0.03)
            bGapLen[i] = sr * (0.06 + random() * 0.05)
            bF0[i] = bBase[i] * 1.25; bF1[i] = bBase[i] * 0.8
        case 1:   // a whistled phrase: a few longer notes that step around
            let steps: (Float, Float, Float, Float, Float) = (1, 1.12, 1.26, 1.5, 0.89)
            let k = Int(random() * 5)
            let step = k == 0 ? steps.0 : k == 1 ? steps.1 : k == 2 ? steps.2 : k == 3 ? steps.3 : steps.4
            bNoteLen[i] = sr * (0.12 + random() * 0.1)
            bGapLen[i] = sr * (0.04 + random() * 0.05)
            bF0[i] = bBase[i] * step; bF1[i] = bF0[i] * (0.95 + random() * 0.15)
        default:  // a trill: one fluttering note
            bNoteLen[i] = sr * (0.35 + random() * 0.25)
            bGapLen[i] = 0
            bF0[i] = bBase[i]; bF1[i] = bBase[i] * 0.92
        }
        bT[i] = 0
    }

    /// Now and then (every 1 to 5 seconds) a bird calls, from near or far,
    /// left or right, over a soft breeze in the leaves.
    private func birds() -> (Float, Float) {
        nextCall -= 1
        if nextCall <= 0 {
            nextCall = sr * (1 + random() * 4)
            for i in 0..<Self.birdCount where bNotes[i] == 0 {
                let kind = random()
                bKind[i] = kind < 0.45 ? 0 : kind < 0.85 ? 1 : 2
                bBase[i] = bKind[i] == 0 ? 3200 + random() * 1300 : bKind[i] == 1 ? 1800 + random() * 1000 : 4500 + random() * 1000
                bNotes[i] = bKind[i] == 0 ? 2 + Int(random() * 4) : bKind[i] == 1 ? 3 + Int(random() * 3) : 1
                bNote[i] = 0
                bLevel[i] = 0.04 + random() * 0.09
                bPan[i] = 0.15 + random() * 0.7
                bPhase[i] = 0
                startNote(i)
                break
            }
        }
        var l: Float = 0, r: Float = 0
        for i in 0..<Self.birdCount where bNotes[i] > 0 {
            if bT[i] < bNoteLen[i] {
                let u = bT[i] / bNoteLen[i]
                var f = bF0[i] + (bF1[i] - bF0[i]) * u
                var amp = sinf(u * .pi); amp *= amp
                if bKind[i] == 1 {           // a little vibrato on whistles
                    bVib[i] += 6 / sr
                    f *= 1 + 0.012 * sinf(bVib[i] * 2 * .pi)
                } else if bKind[i] == 2 {    // the trill's flutter, about 28 a second
                    amp *= 0.5 + 0.5 * sinf(bT[i] / sr * 28 * 2 * .pi)
                }
                bPhase[i] += f / sr
                if bPhase[i] >= 1 { bPhase[i] -= 1 }
                let s = sinf(bPhase[i] * 2 * .pi) * amp * bLevel[i]
                l += s * (1 - bPan[i]); r += s * bPan[i]
            }
            bT[i] += 1
            if bT[i] >= bNoteLen[i] + bGapLen[i] {
                bNote[i] += 1
                if bNote[i] >= bNotes[i] { bNotes[i] = 0 } else { startNote(i) }
            }
        }
        // The breeze: soft, dark noise that rises and falls every 15 seconds or so.
        breeze += 0.07 / sr
        if breeze >= 1 { breeze -= 1 }
        let gust = 0.5 + 0.5 * sinf(breeze * 2 * .pi)
        var bed: (Float, Float) = (0, 0)
        for ch in 0..<2 {
            let lp = mem + lowpassAt + ch
            lp.pointee += 0.04 * (pinkNoise(ch) - lp.pointee)
            if ch == 0 { bed.0 = lp.pointee } else { bed.1 = lp.pointee }
        }
        let air = 0.35 + 0.4 * gust
        // Birds in a wood: a short, soft echo.
        let el = echoL[echoAt], er = echoR[echoAt]
        echoL[echoAt] = l * 0.5 + er * 0.25
        echoR[echoAt] = r * 0.5 + el * 0.25
        echoAt += 1
        if echoAt == echoCount { echoAt = 0 }
        return (l + el * 0.35 + bed.0 * air, r + er * 0.35 + bed.1 * air)
    }

    // MARK: Lo-fi beats

    private func lofiChord(_ bar: Int, level: Float) {
        let c = (bar % 4) * 5
        for k in 0..<5 {
            let v = epNext
            epNext = (epNext + 1) % Self.epCount
            epFreq[v] = chords[c + k]
            epPhase[v] = random()
            epLevel[v] = level * (k == 0 ? 0.8 : 1)
            epPan[v] = 0.35 + 0.3 * Float(k) / 4
        }
        bassFreq = basses[bar % 4]
    }

    private func lofi() -> (Float, Float) {
        let barLen = Int(beatLen * 4)
        let swing = Int(beatLen * 0.09)        // offbeats a little late: the lazy feel
        let pos = lofiT % barLen
        let beat = Int(beatLen)
        let half = beat / 2
        // The beat: kick on 1 and the "and" of 2, snare on 2 and 4,
        // hi-hats on every half beat, the offbeats softer and late.
        if pos == 0 || pos == beat + half + swing { kickEnv = 1; kickPitch = 1; kickPhase = 0 }
        if pos == beat || pos == beat * 3 { snareEnv = 1; snareTone = 1 }
        for h in 0..<8 where pos == h * half + (h % 2 == 1 ? swing : 0) {
            hatEnv = h % 2 == 0 ? 0.7 : 0.45
        }
        // Chords: struck on 1, touched again softly on the "and" of 3.
        if pos == 0 { lofiChord(lofiBar, level: 1); bassEnv = 1 }
        if pos == beat * 2 + half + swing { lofiChord(lofiBar, level: 0.45); bassEnv = 0.7 }
        lofiT += 1
        if lofiT % barLen == 0 { lofiBar = (lofiBar + 1) % 4 }

        // Tape wobble: the pitch drifts gently.
        wobble += 0.45 / sr
        if wobble >= 1 { wobble -= 1 }
        let wow = 1 + 0.0035 * sinf(wobble * 2 * .pi)
        var l: Float = 0, r: Float = 0
        for v in 0..<Self.epCount where epLevel[v] > 0.0005 {
            epPhase[v] += epFreq[v] * wow / sr
            if epPhase[v] >= 1 { epPhase[v] -= 1 }
            let x = epPhase[v] * 2 * .pi
            // A soft electric piano: a sine with a gentle bell on top.
            let s = sinf(x + 0.6 * epLevel[v] * sinf(2 * x)) * epLevel[v] * 0.055
            epLevel[v] *= 1 - 1 / (sr * 1.6)
            l += s * (1 - epPan[v]); r += s * epPan[v]
        }
        // Bass: a round sine that fades over the bar.
        bassPhase += bassFreq * wow / sr
        if bassPhase >= 1 { bassPhase -= 1 }
        let bass = sinf(bassPhase * 2 * .pi) * bassEnv * 0.16
        bassEnv *= 1 - 1 / (sr * 0.9)
        // Kick: a sine that drops from 120 to 45 Hz.
        kickPitch *= 1 - 1 / (sr * 0.03)
        kickPhase += (45 + 75 * kickPitch) / sr
        if kickPhase >= 1 { kickPhase -= 1 }
        let kick = sinf(kickPhase * 2 * .pi) * kickEnv * 0.3
        kickEnv *= 1 - 1 / (sr * 0.18)
        // Snare: a soft brushed noise with a little body.
        let n = white()
        snareHP.1 = 0.9 * (snareHP.1 + n - snareHP.0); snareHP.0 = n
        snareTonePhase += 185 / sr
        if snareTonePhase >= 1 { snareTonePhase -= 1 }
        let snare = snareHP.1 * snareEnv * 0.07 + sinf(snareTonePhase * 2 * .pi) * snareTone * 0.06
        snareEnv *= 1 - 1 / (sr * 0.09)
        snareTone *= 1 - 1 / (sr * 0.03)
        // Hi-hat: a short tick of bright noise.
        let h = white()
        hatHP.1 = 0.6 * (hatHP.1 + h - hatHP.0); hatHP.0 = h
        let hat = hatHP.1 * hatEnv * 0.025
        hatEnv *= 1 - 1 / (sr * 0.02)
        // Vinyl: a faint hiss and a crackle now and then.
        if random() < 4 / sr { crackle = 0.25 + random() * 0.5 }
        let vinyl = white() * crackle * 0.05 + pinkNoise(0) * 0.012
        crackle *= 0.97
        let mono = bass + kick + snare + vinyl
        // Warm it up: soften the top end, like an old tape.
        warm.0 += 0.35 * (l + mono + hat * 0.8 - warm.0)
        warm.1 += 0.35 * (r + mono + hat * 1.2 - warm.1)
        return warm
    }
}
