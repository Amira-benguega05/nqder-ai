// Anonymize photos: pixelate all detected text (signs, names, phone numbers) and faces,
// plus optional manual boxes, then downscale. Uses macOS Vision + Core Image only.
// usage: swift anonymize.swift <in> <out.jpg> [x,y,w,h ...]   (manual boxes, normalized, origin top-left)
import Foundation
import Vision
import CoreImage
import AppKit

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: anonymize <in> <out> [boxes]"); exit(2) }
let inURL = URL(fileURLWithPath: args[1]), outURL = URL(fileURLWithPath: args[2])
guard let src = CIImage(contentsOf: inURL, options: [.applyOrientationProperty: true]) else { print("cannot read \(args[1])"); exit(1) }
let maxSide: CGFloat = 1280
let scale = min(1, maxSide / max(src.extent.width, src.extent.height))
let img = src.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
let W = img.extent.width, H = img.extent.height
let ctx = CIContext()
guard let cg = ctx.createCGImage(img, from: img.extent) else { exit(1) }

var boxes: [CGRect] = []   // normalized, Vision coordinates (origin bottom-left)
let text = VNRecognizeTextRequest()
text.recognitionLevel = .accurate
text.usesLanguageCorrection = false
text.automaticallyDetectsLanguage = true
text.minimumTextHeight = 0.01
let faces = VNDetectFaceRectanglesRequest()
let handler = VNImageRequestHandler(cgImage: cg, options: [:])
try? handler.perform([text, faces])
var nText = 0, nFace = 0
for o in text.results ?? [] { boxes.append(o.boundingBox); nText += 1 }
for o in faces.results ?? [] { boxes.append(o.boundingBox); nFace += 1 }
for a in args.dropFirst(3) {           // manual: x,y,w,h with origin top-left
  let v = a.split(separator: ",").compactMap { Double($0) }
  if v.count == 4 { boxes.append(CGRect(x: v[0], y: 1 - v[1] - v[3], width: v[2], height: v[3])) }
}

var out = img
for b in boxes {
  let padX = b.width * 0.15 + 0.01, padY = b.height * 0.35 + 0.01
  let r = CGRect(x: (b.minX - padX) * W, y: (b.minY - padY) * H, width: (b.width + 2 * padX) * W, height: (b.height + 2 * padY) * H)
    .intersection(img.extent)
  if r.isEmpty { continue }
  let block = max(8, min(r.width, r.height) / 4)
  let pix = img.clampedToExtent()
    .applyingFilter("CIPixellate", parameters: [kCIInputScaleKey: block, kCIInputCenterKey: CIVector(x: r.midX, y: r.midY)])
    .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: block / 3])
    .cropped(to: r)
  out = pix.composited(over: out)
}
guard let outCG = ctx.createCGImage(out, from: img.extent) else { exit(1) }
let rep = NSBitmapImageRep(cgImage: outCG)
// No metadata is copied: a fresh JPEG from pixels only (no EXIF, no GPS).
let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82])!
try! data.write(to: outURL)
print("\(outURL.lastPathComponent)\ttext=\(nText)\tfaces=\(nFace)\tmanual=\(args.count - 3)\t\(Int(W))x\(Int(H))")
