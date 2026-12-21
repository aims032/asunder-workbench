import Foundation
import UIKit
import AsunderCore

/// THE SCOPE'S PICTURES: which picture each phone line carries, and the
/// pictures Asunder can show when she takes the screen over.
///
/// ALL PLACEHOLDERS. Each line's real picture is Evan's footage of that place
/// in the mill ([SCENE FEED: Evan]). To swap one in, put the file in
/// Asunder/Scope/Pictures/ (Xcode picks it up by itself) and change its line below:
///   - a photo (PNG or JPG):        .image("file.png")
///   - a video clip (MP4 or MOV):   .video("file.mp4")
///   - vector art (SVG):            .vector("file.svg")
///     Vector art is drawn as one glowing green beam, like an old lab
///     oscilloscope, instead of a TV picture.
/// Clips loop with their sound off. Phone clips and Apple Motion exports
/// (H.264 or HEVC) both work; ProRes is too big for a phone app, so export
/// Motion clips as H.264 or HEVC.
enum ScopePicture: Equatable {
    case image(String)
    case video(String)
    case vector(String)

    /// The file's name inside the app.
    var file: String {
        switch self {
        case .image(let f), .video(let f), .vector(let f): return f
        }
    }

    /// Where the file is inside the app, or nil if it's missing.
    var url: URL? { ScopePictures.url(file) }
}

enum ScopePictures {
    /// The picture each phone line carries (key = the line's jack name).
    static let line: [String: ScopePicture] = [
        "line-1": .image("placeholder-line-1.png"),
        "line-2": .video("placeholder-line-2.mp4"),
        "line-3": .image("placeholder-line-3.png"),
        "line-4": .vector("placeholder-line-4.svg"),
        "line-5": .image("placeholder-line-5.png"),
        "line-6": .image("placeholder-line-6.png"),
    ]

    /// The pictures Asunder can show (key = the `picture` name in a
    /// ScopeOverride, see AsunderCore/Scope.swift). Keep these small, like
    /// 64 x 48: each pixel of the file becomes one big crisp square on the scope.
    static let override: [String: String] = [
        "placeholder": "placeholder-override.png",
    ]

    /// A file bundled with the app, by name ("placeholder-line-1.png").
    static func url(_ file: String) -> URL? {
        let name = (file as NSString).deletingPathExtension
        let ext = (file as NSString).pathExtension
        return Bundle.main.url(forResource: name, withExtension: ext)
    }

    /// A bundled still, loaded once and kept.
    static func image(_ file: String) -> UIImage? {
        if let cached = cache[file] { return cached }
        guard let url = url(file), let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache[file] = image
        return image
    }

    /// A bundled SVG, read into vector art once and kept.
    static func vectorArt(_ file: String) -> VectorArt? {
        if let cached = artCache[file] { return cached }
        guard let url = url(file), let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let art = VectorArt(svg: text)
        artCache[file] = art
        return art
    }

    private static var cache: [String: UIImage] = [:]
    private static var artCache: [String: VectorArt] = [:]
}
