//
//  SectionPalette.swift
//  Rereminder
//
//  구간(알림으로 나뉜 구간) 색 규칙 — **한 구간은 어디서나 같은 색**이어야 한다.
//  iPhone 과 워치가 같은 색을 써야 해서 Shared 에 있다(예전엔 iOS 뷰 폴더에 있었다).
//  링의 호, 구간 리스트의 점·테두리, 진행 중 가운데 표시가 모두 이 색을 본다.
//  색이 갈라지면 "이 카드가 저 호"라는 연결이 끊긴다.
//

import SwiftUI

enum SectionPalette {
    /// 주황(DSColor.marker)은 클립의 알림 마커 색이라 뺀다. iPhone·워치의 종은 자기 구간의 색을 쓴다(`TimerSections.bellSectionIndex`).
    private static let colors: [Color] = [.blue, .green, .purple, .teal, .pink, .indigo]

    /// 구간 인덱스(경과 순서, 0부터) → 색. 구간이 팔레트보다 많으면 처음부터 다시 쓴다.
    /// 색 개수 — 조명 색 표(`HomeLightPlan.sectionShades`)가 같은 순서·같은 개수여야 한다.
    static var count: Int { colors.count }

    static func color(_ index: Int) -> Color {
        colors[(abs(index) + start) % colors.count]
    }

    // MARK: - 첫 구간은 키 컬러다

    /// 팔레트 순서와 같은 테마 색(`ThemeManager.Theme.presets` 의 hex). 순서를 바꾸면 `colors` 와 함께 바꿀 것.
    private static let themeHexes = ["007AFF", "34C759", "AF52DE", "5AC8FA", "FF2D55", "5856D6"]
    private static let store = UserDefaults(suiteName: "group.leeo.toki")

    /// 팔레트를 어디서부터 쓰나. 고른 키 컬러가 팔레트에 있으면 **그 색이 첫 구간**이고 나머지가 뒤따른다 —
    /// 쓰임새 모드로 키 컬러가 바뀌면 링·종·목록·위젯·조명이 함께 따라간다.
    /// 팔레트에 없는 색(빨강·주황·노랑·모노)이면 예전 그대로 파랑부터다.
    /// 값은 앱이 앱 그룹에 적는 강조색(`SharedAccent`, 키 `theme.accentHex`)에서 읽는다.
    /// 워치의 앱 그룹은 아이폰과 달라 값이 없고, 그래서 손목은 파랑부터다.
    static var start: Int {
        guard let hex = store?.string(forKey: "theme.accentHex") else { return 0 }
        return themeHexes.firstIndex(of: hex.uppercased()) ?? 0
    }
}
