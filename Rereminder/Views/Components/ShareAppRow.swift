//
//  ShareAppRow.swift
//  Rereminder
//
//  설정 ▸ 요금제와 응원 ▸ 친구에게 소개하기.
//
//  누르면 **QR 초대 카드**가 뜬다. 옆에 있는 친구는 그 자리에서 카메라로 비추고, 멀리 있는 친구에게는
//  카드를 그림으로 보낸다(주소도 함께 간다).
//
//  QR 과 링크는 App Store 가 아니라 **App Clip 초대 페이지**다(`web/index.html` → m1zz.github.io/rereminder/).
//  아이폰에서 받은 사람은 설치 없이 App Clip 으로 바로 타이머를 걸어 보고, 거기서 앱을 받는다 —
//  App Store 링크를 보내면 "써 보려면 먼저 깔아야 한다"가 첫 문턱이 된다.
//  아이폰이 아닌 기기에서 열면 같은 페이지가 웹 데모와 App Store 링크를 보여 준다.
//
//  ⚠️ 이 주소는 App Store Connect 의 App Clip 고급 경험 · AASA(`appclips:m1zz.github.io`)와 같은 값이다.
//  바꾸면 세 곳을 함께 고칠 것(CLAUDE.md "App Clip" 절).
//

import SwiftUI
import CoreImage.CIFilterBuiltins
import LeeoKit

struct ShareAppRow: View {
    static let inviteURL = URL(string: "https://m1zz.github.io/rereminder/")!

    @State private var showCard = false

    var body: some View {
        Button {
            showCard = true
        } label: {
            Label(LeeoShareText.entry, systemImage: "qrcode")
        }
        .foregroundStyle(.primary)
        .accessibilityIdentifier("inviteFriend")
        .sheet(isPresented: $showCard) { InviteCardSheet() }
    }
}

// MARK: - 시트

private struct InviteCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    /// 보낼 그림. 화면에 보이는 카드와 같은 뷰를 3배로 한 번 굽는다.
    @State private var rendered: Image?

    private var message: String { LeeoShareText.message(appName: RereminderSpec.displayName) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DSSpacing.xxl) {
                    InviteCard()
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)

                    if let rendered {
                        ShareLink(item: rendered,
                                  subject: Text(RereminderSpec.displayName),
                                  message: Text(verbatim: "\(message) \(ShareAppRow.inviteURL.absoluteString)"),
                                  preview: SharePreview(message, image: rendered)) {
                            Label(LeeoShareText.entry, systemImage: "square.and.arrow.up")
                                .frame(maxWidth: InviteCard.size.width - DSSpacing.xxxl)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DSSpacing.xxl)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task {
            let renderer = ImageRenderer(content: InviteCard().environment(\.locale, locale))
            renderer.scale = 3
            if let image = renderer.uiImage { rendered = Image(uiImage: image) }
        }
    }
}

// MARK: - 카드

/// 그림으로 나가는 카드라 크기·색·글자 크기를 못박는다(받는 사람 화면은 보내는 사람의 설정과 상관없다).
/// 바탕은 앱 아이콘의 어두운 판과 같고, 다이얼은 아이콘과 같은 그림이다(`scripts/app_icon/clip_card.swift … dial`).
private struct InviteCard: View {
    static let size = CGSize(width: 320, height: 470)

    var body: some View {
        VStack(spacing: 14) {
            Image("InviteDial")
                .resizable()
                .frame(width: 124, height: 124)
                .accessibilityHidden(true)

            Text(verbatim: LeeoShareText.message(appName: RereminderSpec.displayName))
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            if let qr = InviteQR.image(for: ShareAppRow.inviteURL.absoluteString) {
                Image(uiImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 148, height: 148)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityLabel(Text(verbatim: ShareAppRow.inviteURL.absoluteString))
                    .accessibilityIdentifier("inviteQR")
            }

            Text("Point your iPhone camera here to try it without installing.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Text(verbatim: "m1zz.github.io/rereminder")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 26)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(
            LinearGradient(colors: [Color(red: 0.078, green: 0.090, blue: 0.157),
                                    Color(red: 0.016, green: 0.020, blue: 0.043)],
                           startPoint: .top, endPoint: .bottom)
        )
        .environment(\.colorScheme, .dark)
    }
}

private enum InviteQR {
    /// 주소를 QR 로. 아이폰 카메라는 App Clip 이 걸린 주소의 QR 을 비추면 클립 카드를 띄운다.
    static func image(for string: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
