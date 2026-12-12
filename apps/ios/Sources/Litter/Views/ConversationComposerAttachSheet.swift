import PencilKit
import SwiftUI

struct ConversationComposerAttachSheet: View {
    @Binding var attachedImages: [UIImage]
    let loadingPhotos: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var sketching = false
    @State private var addedSketch = false
    let onPickPhotoLibrary: () -> Void
    let onChooseFile: (() -> Void)?
    let onTakePhoto: (() -> Void)?

    private var hasRoom: Bool { !loadingPhotos && attachedImages.count < ComposerAttachmentLimits.maxImages }

    var body: some View {
        let rows = 1 + (onChooseFile == nil ? 0 : 1) + (onTakePhoto == nil ? 0 : 1) + (hasRoom ? 1 : 0)
        ScrollView { actions }
            .presentationDetents([.height(90 + 64 * CGFloat(rows)), .large])
            .background(LitterTheme.backgroundGradient.ignoresSafeArea())
            .fullScreenCover(isPresented: $sketching, onDismiss: {
                if addedSketch { dismiss() }
            }) {
                ComposerSketch(canAttach: hasRoom) { image in
                    guard hasRoom, !addedSketch else { return }
                    attachedImages.append(image)
                    addedSketch = true
                    sketching = false
                }
            }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            Text("Attach")
                .litterFont(.headline, weight: .semibold)
                .foregroundColor(LitterTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onPickPhotoLibrary) {
                sheetButtonLabel("Photo Library", systemImage: "photo.on.rectangle")
            }

            if let onChooseFile {
                Button(action: onChooseFile) {
                    sheetButtonLabel("Choose File", systemImage: "folder")
                }
            }

            if let onTakePhoto {
                Button(action: onTakePhoto) {
                    sheetButtonLabel("Take Photo", systemImage: "camera")
                }
            }

            if hasRoom {
                Button { sketching = true } label: {
                    sheetButtonLabel("Sketch", systemImage: "pencil.tip")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 20)
    }

    @ViewBuilder
    private func sheetButtonLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .litterFont(.body, weight: .medium)
                .foregroundColor(LitterTheme.accent)
                .frame(width: 20)

            Text(title)
                .litterFont(.body, weight: .medium)
                .foregroundColor(LitterTheme.textPrimary)

            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .modifier(GlassRoundedRectModifier(cornerRadius: 18))
    }
}

enum SketchImage {
    static let side: CGFloat = 1024

    static func render(_ drawing: PKDrawing) -> UIImage? {
        guard !drawing.strokes.isEmpty else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: side, height: side)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
            UIColor.white.setFill()
            context.fill(bounds)
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                drawing.image(from: bounds, scale: 1).draw(in: bounds)
            }
        }
    }
}

private struct ComposerSketch: View {
    let canAttach: Bool
    let onAttach: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var canvas = PKCanvasView()
    @State private var hasInk = false
    @State private var ink = UIColor.black

    var body: some View {
        NavigationStack {
            VStack {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height)
                    SketchPaper(canvas: canvas, ink: ink, hasInk: $hasInk)
                        .frame(width: SketchImage.side, height: SketchImage.side)
                        .scaleEffect(side / SketchImage.side)
                        .frame(width: side, height: side)
                        .clipped()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                HStack {
                    Button("Undo") {
                        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes.dropLast())
                        hasInk = !canvas.drawing.strokes.isEmpty
                    }.disabled(!hasInk)
                    Spacer()
                    ForEach([UIColor.black, .systemBlue, .systemRed], id: \.self) { color in
                        Button { ink = color } label: {
                            Circle().fill(Color(uiColor: color)).frame(width: 24, height: 24)
                                .overlay(Circle().stroke(.gray, lineWidth: 1))
                                .padding(4)
                                .overlay(Circle().stroke(ink == color ? LitterTheme.accent : .clear, lineWidth: 2))
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(color == .black ? "Black" : color == .systemBlue ? "Blue" : "Red")
                        .accessibilityAddTraits(ink == color ? .isSelected : [])
                    }
                    Spacer()
                    Button("Clear") {
                        canvas.drawing = PKDrawing()
                        hasInk = false
                    }.disabled(!hasInk)
                }
            }
            .padding()
            .background(LitterTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Sketch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Attach") {
                        if let image = SketchImage.render(canvas.drawing) { onAttach(image) }
                    }.disabled(!hasInk || !canAttach)
                }
            }
        }
    }
}

private struct SketchPaper: UIViewRepresentable {
    let canvas: PKCanvasView
    let ink: UIColor
    @Binding var hasInk: Bool

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.overrideUserInterfaceStyle = .light
        canvas.backgroundColor = .white
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        view.tool = PKInkingTool(.pen, color: ink, width: 8)
    }

    func makeCoordinator() -> Coordinator { Coordinator(hasInk: $hasInk) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        @Binding var hasInk: Bool
        init(hasInk: Binding<Bool>) { _hasInk = hasInk }
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            hasInk = !canvasView.drawing.strokes.isEmpty
        }
    }
}
