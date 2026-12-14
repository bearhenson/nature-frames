// Smart drift: finds the part of a photo the eye goes to first (the bird,
// the peak, the lighthouse) with Apple's on-device Vision, so the slow zoom
// can drift toward it instead of a random point. Nothing leaves the Mac and
// it costs no API requests.

import CoreGraphics
import Vision

enum Focus {
    /// The centre of the photo's most eye-catching area, in unit coordinates
    /// (0 to 1, origin bottom-left), or nil when nothing stands out.
    static func point(in image: CGImage) -> CGPoint? {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        guard (try? handler.perform([request])) != nil,
              let result = request.results?.first,
              let objects = result.salientObjects, !objects.isEmpty else { return nil }
        // The most confident areas together; a subject spread over most of
        // the photo isn't worth drifting toward.
        let strong = objects.filter { $0.confidence >= 0.5 }
        let box = (strong.isEmpty ? objects : strong).map(\.boundingBox).reduce(CGRect.null) { $0.union($1) }
        guard !box.isNull, box.width * box.height < 0.7 else { return nil }
        return CGPoint(x: box.midX, y: box.midY)
    }
}
