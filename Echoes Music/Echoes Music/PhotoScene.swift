import Foundation
import ImageIO
import Vision
import CoreImage

enum PhotoScene {
    enum Failure: LocalizedError {
        case unreadable
        var errorDescription: String? { "This photo couldn't be analysed. Try another image or describe the scene." }
    }

    nonisolated static func describe(_ data: Data) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 768
                  ] as CFDictionary) else { throw Failure.unreadable }
            let request = VNClassifyImageRequest()
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            // Restrict labels to environment and objects. No faces, text, location or identity.
            let vocabulary: Set<String> = ["sky","sunset","sunrise","beach","sea","ocean","lake","water","river","mountain",
                "forest","tree","nature","snow","rain","flower","cloud","desert","landscape","park","night","city","street",
                "building","architecture","road","train","car","bridge","outdoor","indoor","food","concert","stage","lights",
                "garden","window","horizon","coast","sun","grass","waterfall","boat","cafe","restaurant","stadium","crowd"]
            var cues = (request.results ?? []).filter { $0.confidence >= 0.18 && vocabulary.contains($0.identifier.lowercased()) }
                .prefix(5).map(\.identifier)
            let ci = CIImage(cgImage: image)
            if let average = CIFilter(name: "CIAreaAverage", parameters: [kCIInputImageKey: ci,
                    kCIInputExtentKey: CIVector(cgRect: ci.extent)])?.outputImage {
                var rgb = [UInt8](repeating: 0, count: 4)
                CIContext().render(average, toBitmap: &rgb, rowBytes: 4, bounds: CGRect(x: 0,y: 0,width: 1,height: 1),
                                   format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
                let light = (Int(rgb[0]) + 2 * Int(rgb[1]) + Int(rgb[2])) / 4
                cues.append(light < 85 ? "dim light" : light > 165 ? "bright light" : "soft light")
                let warmth = Int(rgb[0]) - Int(rgb[2])
                cues.append(warmth > 16 ? "warm colours" : warmth < -16 ? "cool colours" : "neutral colours")
            }
            guard !cues.isEmpty else { throw Failure.unreadable }
            return cues.joined(separator: ", ")
        }.value
    }
}
