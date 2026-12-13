import AppKit
// 사용: swift scripts/app_icon/clip_card.swift Rereminder/AppIcon.icon/Assets <out.png> <폭> <높이>
// App Clip 카드 그림(1800×1200)과 초대 페이지 미리보기 그림(1200×630)을 앱 아이콘과 같은 SVG 로 만든다.
// 끝에 dial 을 붙이면 바탕 없이 다이얼만 투명 PNG 로 낸다(앱 안 초대 카드의 InviteDial 그림).
// 글자는 넣지 않는다 — 카드의 제목·부제는 그림 아래에 따로 뜨고, 넣으면 언어마다 다시 만들어야 한다.
// 투명도 없는 PNG 로 낸다(App Store Connect 요구).
let a = CommandLine.arguments; let dir = a[1], out = a[2]
let W = Int(a[3])!, H = Int(a[4])!
let dialOnly = a.count > 5 && a[5] == "dial"
let cg = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: (dialOnly ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
let top = NSColor(displayP3Red: 0.078, green: 0.090, blue: 0.157, alpha: 1)
let bottom = NSColor(displayP3Red: 0.016, green: 0.020, blue: 0.043, alpha: 1)
if !dialOnly { NSGradient(starting: bottom, ending: top)!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: 90) }
// 다이얼은 높이를 조금 넘게 키워 가운데에 둔다(아이콘 SVG 는 링 둘레에 여백이 있다). 카드가 위아래를 조금 잘라도 링은 남는다.
let side = CGFloat(H) * (dialOnly ? 1.24 : 1.12)
let rect = NSRect(x: (CGFloat(W) - side) / 2, y: (CGFloat(H) - side) / 2, width: side, height: side)
for name in ["ring.svg", "bells.svg", "digits-dark.svg"] {
  NSImage(contentsOfFile: "\(dir)/\(name)")!.draw(in: rect)
}
NSGraphicsContext.restoreGraphicsState()
let rep = NSBitmapImageRep(cgImage: cg.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
