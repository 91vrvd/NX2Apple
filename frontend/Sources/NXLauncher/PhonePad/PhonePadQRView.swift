import SwiftUI
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Crisp nearest-neighbor QR code renderer using built-in CoreImage (zero external dependencies).
package struct PhonePadQRView: View {
    let payload: String
    let size: CGFloat

    package init(payload: String, size: CGFloat = 176) {
        self.payload = payload
        self.size = size
    }

    package var body: some View {
        Group {
            if let img = Self.renderQR(payload) {
                Image(nsImage: img)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "qrcode")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private static func renderQR(_ text: String) -> NSImage? {
        guard !text.isEmpty, let data = text.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}
