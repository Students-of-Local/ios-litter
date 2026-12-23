import SwiftUI

struct PictureStrip: View {
    let thread: ThreadModel
    let pictures: [PictureRequest]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Design.Space.small) {
                ForEach(Array(pictures.enumerated()), id: \.offset) { index, picture in
                    Button {
                        thread.sheet = .image(picture)
                    } label: {
                        PictureThumbnail(data: picture.thumbnail)
                    }
                    .buttonStyle(.plain)
                    .disabled(picture.source == nil && picture.thumbnail == nil)
                    .accessibilityLabel("Image \(index + 1) of \(pictures.count)")
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .defaultScrollAnchor(.trailing)
    }
}

private struct PictureThumbnail: View {
    let data: Data?

    var body: some View {
        picture
            .frame(width: Design.Size.thumbnail, height: Design.Size.thumbnail)
            .background(Design.surface)
            .clipShape(.rect(cornerRadius: Design.Size.cardRadius))
            .contentShape(Rectangle())
    }

    @ViewBuilder private var picture: some View {
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Image(systemName: "photo")
                .foregroundStyle(.secondary)
        }
    }
}

struct PictureView: View {
    let store: Store
    let thread: ThreadModel
    let request: PictureRequest
    @State private var picture = Loading<UIImage>.waiting

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Image")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { CloseButton() }
        }
        .task { await load() }
    }

    @ViewBuilder private var content: some View {
        switch picture {
        case .waiting:
            WaitingLine(text: "Loading the image\u{2026}")
                .padding(Design.Space.large)
        case .failed(let message):
            FailureLine(message: message) {
                Task { await load() }
            }
            .padding(Design.Space.large)
        case .ready(let image):
            ZoomView(image: image)
                .accessibilityLabel("Image")
        }
    }

    private func load() async {
        picture = .waiting
        do {
            guard let data = try await data(), let image = await UIImage(data: data)?.byPreparingForDisplay() else {
                picture = .failed("The image could not be read.")
                return
            }
            picture = .ready(image)
        } catch is CancellationError {
            return
        } catch {
            picture = .failed(error.localizedDescription)
        }
    }

    private func data() async throws -> Data? {
        guard let source = request.source else { return request.thumbnail }
        return try await store.picture(source, in: thread.key)
    }
}

private struct ZoomView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> ZoomingImage {
        ZoomingImage(image)
    }

    func updateUIView(_ view: ZoomingImage, context: Context) {}
}

private final class ZoomingImage: UIScrollView, UIScrollViewDelegate {
    private let picture: UIImageView

    init(_ image: UIImage) {
        picture = UIImageView(image: image)
        super.init(frame: .zero)
        picture.contentMode = .scaleAspectFit
        addSubview(picture)
        delegate = self
        maximumZoomScale = 6
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if zoomScale == 1, picture.frame.size != bounds.size {
            picture.frame = CGRect(origin: .zero, size: bounds.size)
            contentSize = bounds.size
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        picture
    }
}
