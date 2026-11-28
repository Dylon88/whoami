// 把 PDF 每一页渲染成 PNG，用来检查版式。
// 用法：swift tools/pdf-pages.swift <pdf> <输出前缀> [缩放，默认 2]
// 产出：<前缀>-p1.png, <前缀>-p2.png ...

import Foundation
import PDFKit
import AppKit

let args = CommandLine.arguments
guard args.count >= 3 else {
    print("usage: pdf-pages.swift <pdf> <outPrefix> [scale]")
    exit(2)
}
let pdfPath = args[1]
let outPrefix = args[2]
let scale = args.count >= 4 ? (Double(args[3]) ?? 2.0) : 2.0

guard let doc = PDFDocument(url: URL(fileURLWithPath: pdfPath)) else {
    print("打不开 PDF：\(pdfPath)")
    exit(1)
}

for i in 0..<doc.pageCount {
    guard let page = doc.page(at: i) else { continue }
    let box = page.bounds(for: .mediaBox)
    let w = Int(box.width * scale), h = Int(box.height * scale)
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                     isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0) else { continue }
    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { continue }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.setFillColor(NSColor.white.cgColor)
    cg.fill(CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
    cg.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    page.draw(with: .mediaBox, to: cg)
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else { continue }
    let out = "\(outPrefix)-p\(i + 1).png"
    try? data.write(to: URL(fileURLWithPath: out))
    print(out)
}
