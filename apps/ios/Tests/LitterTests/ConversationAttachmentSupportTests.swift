import PencilKit
import UIKit
import XCTest
@testable import Litter

final class ConversationAttachmentSupportTests: XCTestCase {
    func testSketchAttachmentKeepsInkAndWhitePaper() throws {
        XCTAssertNil(SketchImage.render(PKDrawing()))
        let points = (0...8).map { index in
            PKStrokePoint(location: CGPoint(x: 640 + index * 32, y: 768), timeOffset: Double(index) / 60,
                          size: CGSize(width: 12, height: 12), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let stroke = PKStroke(ink: PKInk(.pen, color: .black),
                              path: PKStrokePath(controlPoints: points, creationDate: Date()))
        var paper: UIImage?
        UITraitCollection(userInterfaceStyle: .dark).performAsCurrent {
            paper = SketchImage.render(PKDrawing(strokes: [stroke]))
        }
        let file = try XCTUnwrap(ConversationAttachmentSupport.prepareImage(try XCTUnwrap(paper)))
        let image = try XCTUnwrap(UIImage(data: file.data)?.cgImage)
        XCTAssertEqual(file.mimeType, "image/jpeg")
        XCTAssertEqual(image.width, 1024)
        XCTAssertEqual(image.height, 1024)
        func brightness(_ at: CGFloat) throws -> UInt8 {
            let pixel = try XCTUnwrap(image.cropping(to: CGRect(x: at, y: at, width: 1, height: 1)))
            let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8,
                bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
            context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return try XCTUnwrap(context.data).load(as: UInt8.self)
        }
        XCTAssertLessThan(try brightness(768), 50)
        XCTAssertGreaterThan(try brightness(50), 240)
    }

    func testBuildTurnInputsOmitsWhitespaceOnlyTextAndKeepsAttachmentInput() {
        let attachment = AppUserInput.image(url: "data:image/png;base64,abc")

        let inputs = ConversationAttachmentSupport.buildTurnInputs(
            text: "   \n",
            additionalInput: [attachment]
        )

        XCTAssertEqual(inputs.count, 1)
        guard case .image(let url)? = inputs.first else {
            return XCTFail("Expected image input")
        }
        XCTAssertEqual(url, "data:image/png;base64,abc")
    }

    func testPreparedAttachmentCreatesImageUserInput() throws {
        let attachment = try XCTUnwrap(
            PreparedImageAttachment(
                data: Data([0x01, 0x02, 0x03]),
                mimeType: "image/png"
            ) as PreparedImageAttachment?
        )

        guard case .image(let url) = attachment.userInput else {
            return XCTFail("Expected image user input")
        }

        XCTAssertEqual(url, "data:image/png;base64,AQID")
    }

    func testPrepareImageUsesPNGWhenImageHasTransparency() {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.clear.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 1, y: 1, width: 2, height: 2))
        }

        let attachment = ConversationAttachmentSupport.prepareImage(image)

        XCTAssertEqual(attachment?.mimeType, "image/png")
        XCTAssertNotNil(attachment?.data)
    }

    func testPrepareImageUsesJPEGWhenImageIsOpaque() {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4), format: format).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }

        let attachment = ConversationAttachmentSupport.prepareImage(image)

        XCTAssertEqual(attachment?.mimeType, "image/jpeg")
        XCTAssertNotNil(attachment?.data)
    }

    func testUnreadableImagePathDoesNotFallBackToFileAttachment() {
        let url = URL(fileURLWithPath: "/tmp/litter-missing-image.jpeg")

        let picked = ConversationAttachmentSupport.loadPickedFile(at: url)

        XCTAssertNil(picked)
    }

    func testPhotosLibraryInternalPathDoesNotBecomeFileAttachment() {
        let url = URL(
            fileURLWithPath: "/Users/example/Pictures/Photos Library.photoslibrary/resources/derivatives/4/photo.txt"
        )

        let picked = ConversationAttachmentSupport.loadPickedFile(at: url)

        XCTAssertNil(picked)
    }

    func testPhotosLibraryInternalPathDetection() {
        XCTAssertTrue(
            ConversationAttachmentSupport.isPhotosLibraryInternalPath(
                "/Users/example/Pictures/Photos Library.photoslibrary/resources/derivatives/4/photo.jpeg"
            )
        )
        XCTAssertFalse(
            ConversationAttachmentSupport.isPhotosLibraryInternalPath(
                "/Users/example/Desktop/photo.jpeg"
            )
        )
    }

    func testUnreadableNonImagePathCanStillBeMentionedAsFileAttachment() {
        let url = URL(fileURLWithPath: "/tmp/litter-missing-file.txt")

        let picked = ConversationAttachmentSupport.loadPickedFile(at: url)

        guard case .file(let attachment)? = picked else {
            return XCTFail("Expected file attachment")
        }
        XCTAssertEqual(attachment.label, "litter-missing-file")
        XCTAssertEqual(attachment.path, "/tmp/litter-missing-file.txt")
    }
}
