import Foundation
import Testing
@testable import QuillKit

struct InlineAttachmentTests {
    private func b64(_ s: String) -> String {
        Data(s.utf8).base64EncodedString().replacing("+", with: "-").replacing("/", with: "_")
    }

    private func payload(htmlBody: String) throws -> GmailResource.Part {
        let json = """
        {"mimeType":"multipart/related","parts":[
          {"partId":"0","mimeType":"text/html","filename":"","body":{"size":1,"data":"\(b64(htmlBody))"}},
          {"partId":"1","mimeType":"image/png","filename":"nesto_en.png",
           "headers":[{"name":"Content-ID","value":"<Nesto_EN>"},{"name":"Content-Disposition","value":"attachment; filename=nesto_en.png"}],
           "body":{"size":10,"attachmentId":"a1"}},
          {"partId":"2","mimeType":"image/png","filename":"photo.png",
           "headers":[{"name":"Content-Disposition","value":"attachment; filename=photo.png"}],
           "body":{"size":10,"attachmentId":"a2"}}
        ]}
        """
        return try JSONDecoder().decode(GmailResource.Part.self, from: Data(json.utf8))
    }

    @Test func brandImageReferencedByTheBodyIsNotAnAttachment() throws {
        let part = try payload(htmlBody: #"<img src="cid:Nesto_EN">"#)
        let names = MessageContent.attachments(of: part, messageID: "m").map(\.filename)
        #expect(names == ["photo.png"])
    }

    @Test func unreferencedImageStaysAnAttachment() throws {
        let part = try payload(htmlBody: "<p>hi</p>")
        let names = MessageContent.attachments(of: part, messageID: "m").map(\.filename)
        #expect(names == ["nesto_en.png", "photo.png"])
    }

    @Test func imageBadgeShowsTheRealExtension() {
        let attachment = Attachment(id: "1", filename: "a.png", byteCount: 1)
        #expect(attachment.badge == "PNG")
    }
}
