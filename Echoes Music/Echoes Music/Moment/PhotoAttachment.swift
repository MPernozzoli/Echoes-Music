import ImageIO
import Observation
import PhotosUI
import SwiftUI

/// The photo attached to the words being written, together with the cues read from it. One
/// owner for both (the store holds it), so a photo is never left on the page without its cues,
/// nor the cues without their photo. It is read on the device and never stored: only the cues
/// go with the request.
@MainActor @Observable
final class PhotoAttachment {
    enum Status { case none, reading, read, failed }

    var item: PhotosPickerItem?
    private(set) var preview: CGImage?
    private(set) var status = Status.none
    /// What was seen in the photo, once it has been read. Never written to disk.
    private(set) var cues: String?

    var isAttached: Bool { item != nil }

    /// Run from `.task(id: item)`: reads the picked photo and keeps its cues.
    func read() async {
        cues = nil
        guard let item else {
            preview = nil
            if status != .failed { status = .none }
            return
        }
        status = .reading
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw PhotoScene.Failure.unreadable }
            preview = Self.thumbnail(data)
            let cues = try await PhotoScene.describe(data)
            try Task.checkCancellation()
            self.cues = cues
            status = .read
        } catch {
            guard !Task.isCancelled else { return }
            status = .failed
            preview = nil
            self.item = nil
        }
    }

    /// The person took the photo away.
    func remove() {
        guard item != nil || status != .none else { return }
        reset()
    }

    /// The request was answered, the words expired, or another moment opened: photo and cues leave together.
    func reset() {
        item = nil
        preview = nil
        status = .none
        cues = nil
    }

    private static func thumbnail(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 660
        ] as CFDictionary)
    }
}

/// The attached photo as the page shows it: 148pt high in its own proportions, up to 220 wide.
struct PhotoPreview: View {
    let photo: PhotoAttachment
    var height: CGFloat = 148
    let onRemove: () -> Void

    var body: some View {
        if let image = photo.preview {
            let ratio = CGFloat(image.width) / CGFloat(max(image.height, 1))
            let maxWidth = height * 220 / 148
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: min(height * ratio, maxWidth), height: height)
                .clipShape(.rect(cornerRadius: Radius.artwork(height), style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Button(action: onRemove) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.ink)
                            .frame(width: 24, height: 24)
                            .background(Color.raised, in: .circle)
                            .frame(width: Space.target, height: Space.target, alignment: .topTrailing)
                            .padding(6)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove photo")
                }
        }
    }
}

/// The attached photo, in words: that it is being looked at, or that it could not be made out.
/// What was seen in it stays inside the engine.
struct PhotoStatusLine: View {
    let photo: PhotoAttachment

    var body: some View {
        switch photo.status {
        case .none, .read:
            EmptyView()
        case .reading:
            Text("Looking at your photo…").font(.fact).foregroundStyle(.ink2)
        case .failed:
            Text("I can’t make this photo out. Try another, or tell me what’s in it.").font(.fact).foregroundStyle(.ink2)
        }
    }
}
