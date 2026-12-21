import AVFoundation
import CoreImage
import UIKit

/// Plays a bundled video clip on a loop with its sound off, and hands out its
/// latest frame as a picture, so the scope's tube can draw it like any still.
final class ClipPlayer {
    private let player: AVQueuePlayer
    private let looper: AVPlayerLooper
    private let output: AVPlayerItemVideoOutput
    private let pixels = CIContext()
    private var latest: UIImage?

    init?(file: String) {
        guard let url = ScopePictures.url(file) else { return nil }
        let item = AVPlayerItem(url: url)
        output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        player = AVQueuePlayer()
        player.isMuted = true
        // The looper plays copies of the item one after another, forever.
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.play()
    }

    /// The clip's newest frame (or the last one, if no new frame is ready).
    func frame() -> UIImage? {
        guard let item = player.currentItem else { return latest }
        if !item.outputs.contains(output) { item.add(output) }
        let time = output.itemTime(forHostTime: CACurrentMediaTime())
        if output.hasNewPixelBuffer(forItemTime: time),
           let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil),
           let image = pixels.createCGImage(CIImage(cvPixelBuffer: buffer),
                                            from: CGRect(x: 0, y: 0,
                                                         width: CVPixelBufferGetWidth(buffer),
                                                         height: CVPixelBufferGetHeight(buffer))) {
            latest = UIImage(cgImage: image)
        }
        return latest
    }

    deinit { player.pause() }
}
