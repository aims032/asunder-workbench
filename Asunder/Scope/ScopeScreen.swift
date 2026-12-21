import SwiftUI
import AsunderCore

/// THE SCOPE'S SCREEN: whatever is on the phone line patched into the SCOPE
/// jack on the switchboard, shown one of three ways (the mode switch):
///   - WAVEFORM: the sound on the line as a wave, like a lab oscilloscope
///     (Evan, Nov 25; ScopeBeams.swift).
///   - XY: the left sound channel moves the beam sideways and the right
///     moves it up and down, so a stereo sound draws a figure (ScopeBeams.swift).
///   - PICTURE: the line's picture (Evan, Nov 23). Photos and clips are drawn
///     as an old TV tube (ScopeTube.metal); vector art as a glowing line
///     drawing (XYTrace.swift).
/// Once the analyzer's MARK key has pinned a transmission, it shows THE CLOSER
/// VIEW of it instead: two beams, CH 1 and CH 2 (AsunderCore/CloserView.swift).
///
/// How clear it is follows the dial: tune in and the snow clears, the roll
/// stops, the color comes back. All the look numbers are in ScopeTuning.
///
/// Only the screen is built. The case and controls around it are Evan's
/// artwork (Phase 4).
///
/// TEST ONLY: press and hold the screen to preview Asunder's override for a
/// few seconds, using the placeholder picture.
struct ScopeScreen: View {
    let model: ScopeModel
    let panel: ScopePanelState

    /// The clip on the patched line, if it carries one. Made when the line changes.
    @State private var clip: ClipPlayer?
    @State private var clipFile: String?

    var body: some View {
        let picture = model.line.flatMap { ScopePictures.line[$0] }
        let closer = model.closerView
        ZStack(alignment: .topLeading) {
            if let closer {
                CloserViewTrace(model: model, panel: panel, entry: closer)
            } else {
                switch panel.mode {
                case .waveform:
                    WaveTrace(model: model, panel: panel)
                case .xy:
                    XYBeam(model: model, panel: panel)
                case .picture:
                    if case .vector(let file) = picture {
                        XYTrace(model: model, art: ScopePictures.vectorArt(file))
                    } else {
                        tube(picture)
                    }
                }
            }

            // Asunder's crisp pixels, over the beam (the tube draws its own).
            if closer != nil || panel.mode != .picture || isVector(picture) {
                overridePixels
            }

            Text("SCOPE · \(closer.map(TuningIn.dialLabel) ?? model.line?.uppercased() ?? "NO LINE")")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Color(hex: 0x7d858a))
                .padding(.leading, 10)
                .padding(.top, 6)
                .allowsHitTesting(false)
        }
        .background(Color(hex: 0x050605))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        .onLongPressGesture { model.startPreview() }
        .onChange(of: picture, initial: true) { _, picture in
            // Start (or stop) the clip when the patched line changes.
            if case .video(let file) = picture {
                if clipFile != file {
                    clip = ClipPlayer(file: file)
                    clipFile = file
                }
            } else {
                clip = nil
                clipFile = nil
            }
        }
    }

    private func isVector(_ picture: ScopePicture?) -> Bool {
        if case .vector = picture { return true }
        return false
    }

    /// The override's picture: a still. With nothing patched in there's no
    /// picture to show, so it stands in for the line's picture too (hidden
    /// under the snow anyway).
    private var overrideImage: UIImage? {
        ScopePictures.override[ScopeModel.previewPicture].flatMap(ScopePictures.image)
    }

    /// Asunder's pixels drawn sharp over the beam modes, fading with the override.
    private var overridePixels: some View {
        Group {
            if let image = overrideImage, model.overrideAmount > 0 {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fill)
                    .opacity(model.overrideAmount)
            }
        }
        .allowsHitTesting(false)
    }

    /// The old TV tube, drawing the line's still or the clip's latest frame.
    private func tube(_ picture: ScopePicture?) -> some View {
        GeometryReader { geo in
            let still: UIImage? = switch picture {
            case .image(let file): ScopePictures.image(file)
            case .video: clip?.frame()
            default: nil
            }
            let override = overrideImage ?? UIImage()
            let shown = still ?? override
            let look = model.look
            let T = ScopeTuning.self
            let size = CGSize(width: max(1, geo.size.width), height: max(1, geo.size.height))
            Rectangle()
                .fill(.black)
                .colorEffect(ShaderLibrary.scopeTube(
                    .float2(size),
                    .float(model.time),
                    .float(model.roll),
                    .float(look.picture),
                    .float(look.snow),
                    .float(look.smear),
                    .float(look.jitter),
                    .float(look.color),
                    .float(Double(T.scanlines)),
                    .float(Double(T.pictureColumns)),
                    .float(T.scanlineDepth),
                    .float(T.bulge),
                    .float(T.vignette),
                    .float(T.glow),
                    .float(T.snowRate),
                    .float(model.overrideAmount),
                    .float(Double(T.overridePixels)),
                    .image(Image(uiImage: shown)),
                    .float2(shown.size),
                    .image(Image(uiImage: override)),
                    .float2(override.size)
                ))
        }
    }
}
