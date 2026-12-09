//
//  ShareAppRow.swift
//  Rereminder
//
//  설정 ▸ 요금제와 응원 ▸ 친구에게 소개하기.
//
//  링크는 App Store 가 아니라 **App Clip 초대 페이지**다(`web/index.html` → m1zz.github.io/rereminder/).
//  아이폰에서 받은 사람은 설치 없이 App Clip 으로 바로 타이머를 걸어 보고, 거기서 앱을 받는다 —
//  App Store 링크를 보내면 "써 보려면 먼저 깔아야 한다"가 첫 문턱이 된다.
//  아이폰이 아닌 기기에서 열면 같은 페이지가 웹 데모와 App Store 링크를 보여 준다.
//
//  ⚠️ 이 주소는 App Store Connect 의 App Clip 고급 경험 · AASA(`appclips:m1zz.github.io`)와 같은 값이다.
//  바꾸면 세 곳을 함께 고칠 것(CLAUDE.md "App Clip" 절).
//

import SwiftUI
import LeeoKit

struct ShareAppRow: View {
    static let inviteURL = URL(string: "https://m1zz.github.io/rereminder/")!

    var body: some View {
        ShareLink(item: Self.inviteURL,
                  subject: Text(RereminderSpec.displayName),
                  message: Text(LeeoShareText.message(appName: RereminderSpec.displayName))) {
            Label(LeeoShareText.entry, systemImage: "square.and.arrow.up")
        }
        .foregroundStyle(.primary)
    }
}
