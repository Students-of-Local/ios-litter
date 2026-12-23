import ImageIO
import PhotosUI
import SwiftUI

enum Photo {
    private static let longSide = 2_048
    private static let quality = 0.85

    struct Failure: LocalizedError {
        var errorDescription: String? { "The photo could not be read." }
    }

    @concurrent
    static func jpeg(from data: Data) async throws -> Data {
        try shrink(data)
    }

    @concurrent
    static func jpeg(from image: UIImage) async throws -> Data {
        guard let data = image.jpegData(compressionQuality: 1) else { throw Failure() }
        return try shrink(data)
    }

    private static func shrink(_ data: Data) throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longSide,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let jpeg = UIImage(cgImage: image).jpegData(compressionQuality: quality) else { throw Failure() }
        return jpeg
    }
}

struct AttachButton: View {
    let draft: Draft
    let complain: (String) -> Void
    @State private var picked: [PhotosPickerItem] = []
    @State private var showsLibrary = false
    @State private var showsCamera = false

    var body: some View {
        Menu {
            Button("Photo Library", systemImage: "photo.on.rectangle") { showsLibrary = true }
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Camera", systemImage: "camera") { showsCamera = true }
            }
        } label: {
            Image(systemName: "plus")
                .touchTarget()
        }
        .accessibilityLabel("Add photos")
        .photosPicker(isPresented: $showsLibrary, selection: $picked, maxSelectionCount: 8, matching: .images)
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            Task { await add(items) }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraView { image in
                showsCamera = false
                if let image {
                    Task { await add(image) }
                }
            }
            .ignoresSafeArea()
        }
    }

    private func add(_ items: [PhotosPickerItem]) async {
        for item in items {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { throw Photo.Failure() }
                draft.attach(try await Photo.jpeg(from: data))
            } catch {
                complain("Could not add a photo: \(error.localizedDescription)")
            }
        }
    }

    private func add(_ image: UIImage) async {
        do {
            draft.attach(try await Photo.jpeg(from: image))
        } catch {
            complain("Could not add the photo: \(error.localizedDescription)")
        }
    }
}

struct AttachmentStrip: View {
    let draft: Draft

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Design.Space.small) {
                ForEach(draft.images) { attachment in
                    AttachmentTile(attachment: attachment) { draft.remove(attachment) }
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

private struct AttachmentTile: View {
    let attachment: Attachment
    let remove: () -> Void
    @State private var image: UIImage?

    var body: some View {
        HStack(spacing: 0) {
            picture
                .frame(width: Design.Size.attachment, height: Design.Size.attachment)
                .background(Design.surface)
                .clipShape(.rect(cornerRadius: Design.Size.chipRadius))
                .accessibilityLabel("Attached photo")
            Button(action: remove) {
                Image(systemName: "xmark")
                    .touchTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove photo")
        }
        .task {
            let side = Design.Size.attachment * 3
            image = await UIImage(data: attachment.jpeg)?.byPreparingThumbnail(ofSize: CGSize(width: side, height: side))
        }
    }

    @ViewBuilder private var picture: some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Color.clear
        }
    }
}

private struct CameraView: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(done: done)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let done: (UIImage?) -> Void

        init(done: @escaping (UIImage?) -> Void) {
            self.done = done
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            done(nil)
        }
    }
}
