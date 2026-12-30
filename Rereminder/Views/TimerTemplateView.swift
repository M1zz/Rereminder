//
//  TimerTemplateView.swift
//  Rereminder
//
//  Created by POS on 8/26/25.
//

import Foundation
import SwiftData
import SwiftUI
import LeeoKit

struct TimerTemplateView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @Query(sort: [SortDescriptor(\Timer.createdAt, order: .reverse)])
    private var allTemplates: [Timer]

    // 즐겨찾기 먼저, 그 Next 최근 사용 순으로 정렬
    private var templates: [Timer] {
        allTemplates.sorted { t1, t2 in
            // 즐겨찾기가 우선
            if t1.isFavorite != t2.isFavorite {
                return t1.isFavorite
            }
            // 최근 사용 시간이 있으면 그것으로 정렬
            if let d1 = t1.lastUsedAt, let d2 = t2.lastUsedAt {
                return d1 > d2
            }
            // 한쪽만 사용 기록이 있으면 그쪽 우선
            if t1.lastUsedAt != nil { return true }
            if t2.lastUsedAt != nil { return false }
            // 둘 다 없으면 생성일로 정렬
            return t1.createdAt > t2.createdAt
        }
    }

    @State private var editingTimer: Timer?
    @State private var editName: String = ""
    @State private var editLabel: String = ""
    @State private var editColorHex: String = "#007AFF"
    @State private var showPaywall = false
    @State private var paywallFeature: ProGate.Feature? = .unlimitedTemplates

    /// ⚠️ 관찰이 목적 — `ProGate` 는 static 이라 Pro 상태 변화로 다시 그려지지 않는다.
    @ObservedObject private var store = StoreManager.shared

    private var canRememberSetup: Bool { store.canRemember || ProGate.canRememberSetup }

    @ObservedObject var screenVM: TimerScreenViewModel
    let onSelect: (Timer) -> Void

    var body: some View {
        NavigationStack {
            // ⚠️ `Group` 으로 묶지 말 것 — 아래 수식어가 가지마다 따로 붙어 도구 막대 버튼이 둘이 된다.
            VStack(spacing: 0) {
                if templates.isEmpty {
                    ContentUnavailableView(
                        "No saved templates",
                        systemImage: "clock.badge.questionmark",
                        // 새로 설치한 사람은 저절로 저장되지 않는다(`BlankStart`)
                        description: BlankStart.isNewInstall ? nil : Text("Templates are automatically saved when you start a timer")
                    )
                    .padding(.top, 40)
                    if hasUnsavedChanges || !screenVM.isAtDefaultSetup {
                        List {
                            saveSection
                            resetSection
                        }
                    }
                } else {
                    List {
                        saveSection
                        Section {
                            ForEach(templates) { t in
                                templateRow(for: t)
                            }
                        }
                        resetSection
                    }
                    .listStyle(.insetGrouped)
                }
                // 목록 아래에 자리를 잡는다. 목록 위에 띄우면(safeAreaInset) 저장한 설정 줄을 가린다.
                if !canRememberSetup {
                    Button {
                        paywallFeature = .unlimitedTemplates
                        showPaywall = true
                    } label: {
                        HStack(spacing: 8) {
                            ProBadge(small: true)
                            Text("Let the app remember your setups")
                                .font(.body.weight(.medium))
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.forward")
                                .font(.body)
                        }
                        .padding(14)
                        .background(Color(uiColor: .secondarySystemBackground),
                                    in: RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
            // 피사계 심도: 이름 · 색을 고치는 시트가 뜬 동안 목록이 뒤로 물러난다.
            .leeoDepth(editingTimer != nil)
            .navigationTitle("Saved setups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // 지금 다이얼의 타이머를 링크로 보낸다. 받은 사람은 설치 없이 App Clip 으로 그대로 건다.
                ToolbarItem(placement: .topBarTrailing) {
                    if let link = TimerShareLink.url(mainSeconds: screenVM.normalizedCurrentConfig.mainSec,
                                                     offsets: screenVM.normalizedCurrentConfig.offsets) {
                        ShareLink(item: link, message: Text(shareMessage))
                    }
                }
            }
            .paywallGate(isPresented: $showPaywall, feature: paywallFeature)
        }
        .sheet(item: $editingTimer) { timer in
            editSheet(for: timer)
        }
    }

    private var canSave: Bool {
        store.canRemember || ProGate.canSaveTemplate(
            currentCount: allTemplates.filter { !Timer.seedTemplateNames.contains($0.name) }.count)
    }

    /// 지금 다이얼과 같은 저장본이 없다.
    /// ⚠️ 기본 설정이라고 저장을 숨기지 말 것 — 10분 그대로를 저장해 위젯에서 시작하고 싶은 사람에게 길이 없었다.
    private var hasUnsavedChanges: Bool {
        let cfg = screenVM.normalizedCurrentConfig
        guard cfg.mainSec > 0 else { return false }
        let finish: String? = screenVM.finishMessage.isEmpty ? nil : screenVM.finishMessage
        return !allTemplates.contains {
            $0.mainSeconds == cfg.mainSec
                && $0.prealertOffsetsSec == cfg.offsets
                && $0.prealertMessages == screenVM.prealertMessages
                && $0.finishMessage == finish
        }
    }

    @ViewBuilder
    private var saveSection: some View {
        if hasUnsavedChanges {
            Section {
                Button {
                    guard canSave else {
                        paywallFeature = .unlimitedTemplates
                        showPaywall = true
                        return
                    }
                    screenVM.saveCurrentAsTemplate()
                    // 한 번 저장해 본 사람에게는 더 권하지 않는다
                    FeatureTips.markTemplateSaved()
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: DSSpacing.xxs) {
                        Label(String(localized: "Save"), systemImage: "bookmark.fill")
                            .font(.body.weight(.semibold))
                        Text(detailText(mainSeconds: screenVM.normalizedCurrentConfig.mainSec,
                                        offsets: screenVM.normalizedCurrentConfig.offsets))
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .accessibilityLabel(String(localized: "Save the current settings as a template"))
                .accessibilityInputLabels([Text("Save")])
            } footer: {
                // 무료 자리가 찼을 때 돈을 내지 않고 계속 쓰는 길: 지금 개수로 세므로 하나를 지우면 저장된다(`ProGate.canSaveTemplate`).
                if !canSave {
                    Text("Your free saved setups are full. Delete one to save this setup.")
                        .font(.body)
                }
            }
        }
    }

    @ViewBuilder
    private var resetSection: some View {
        if !screenVM.isAtDefaultSetup {
            Section {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { screenVM.resetToDefaultSetup() }
                    dismiss()
                } label: {
                    Text("Reset the timer to the default setup")
                        .font(.body)
                }
            }
        }
    }

    /// 링크와 함께 가는 한 줄 — 친구에게 소개하기와 같은 말이다.
    private var shareMessage: String { LeeoShareText.message(appName: RereminderSpec.displayName) }

    private func detailText(mainSeconds: Int, offsets: [Int]) -> String {
        ([TimeMapper.durationText(mainSeconds)] + offsets.sorted().map(AlertPresets.label)).joined(separator: " · ")
    }

    @ViewBuilder
    private func templateRow(for timer: Timer) -> some View {
        Button {
            AnalyticsManager.log(.presetUsed(name: timer.name))
            onSelect(timer)
            dismiss()
        } label: {
            HStack(alignment: .top, spacing: DSSpacing.lg) {
                // 어떤 타이머인지 이름보다 먼저 모양으로 보인다
                OnboardingDemoRing(totalSeconds: max(1, timer.mainSeconds),
                                   alerts: alerts(of: timer),
                                   elapsed: 0, size: 68, showsTime: false)
                    .padding(DSSpacing.xs)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    rowTitle(for: timer)
                    alertChips(for: timer)
                    rowExtras(for: timer)
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)

                // 즐겨찾기 아이콘
                Button {
                    toggleFavorite(timer)
                } label: {
                    Image(systemName: timer.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(timer.isFavorite ? .yellow : .gray)
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(timer.isFavorite ? String(localized: "Remove from favorites") : String(localized: "Add to favorites"))
            }
            .padding(.vertical, DSSpacing.xs)
            // 즐겨찾기를 켜는 순간 줄 위에서 별이 터진다(끌 때는 조용히).
            .modifier(FavoriteBurst(isOn: timer.isFavorite))
        }
        // 목록 안 버튼은 기본이 파란 글자다. 저장한 설정이 전부 링크처럼 읽히지 않게 한다.
        .buttonStyle(.plain)
        .accessibilityHint(String(localized: "Applies this template to the timer"))
        .contextMenu {
            Button {
                startEdit(timer)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            if let link = TimerShareLink.url(mainSeconds: timer.mainSeconds, offsets: timer.prealertOffsetsSec) {
                ShareLink(item: link, message: Text(shareMessage))
            }
            Button(role: .destructive) {
                delete(timer)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                startEdit(timer)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.blue)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                delete(timer)
            } label: {
                Image(systemName: "trash")
            }
        }
    }

    // MARK: - 줄의 내용
    //
    // 예전 줄은 "Main 10 min / Pre-alert 3 min, 1 min" 한 줄에 전부 몰려 있어 읽히지 않았다(제보 2026-12-21).
    // 지금은 한 줄에 한 가지다: 얼마짜리인가 → 언제 울리나(링과 같은 색) → 반복·구간 → 얼마나 써 왔나.

    private func alerts(of timer: Timer) -> [Int] {
        timer.prealertOffsetsSec.filter { $0 > 0 && $0 < timer.mainSeconds }.sorted(by: >)
    }

    /// 얼마짜리 타이머인가. 직접 붙인 이름이 있으면 이름이 먼저고 시간이 그 옆에 선다.
    @ViewBuilder
    private func rowTitle(for timer: Timer) -> some View {
        let duration = TimeMapper.durationText(timer.mainSeconds)
        let isNamed = !Timer.isGeneratedName(timer.name)
        VStack(alignment: .leading, spacing: DSSpacing.xxs) {
            HStack(spacing: DSSpacing.sm) {
                Text(isNamed ? timer.displayName : duration)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .allowsTightening(true)
                if !timer.label.isEmpty {
                    Text(timer.displayLabel)
                        .font(DSFont.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, DSSpacing.sm)
                        .padding(.vertical, DSSpacing.xxs + 1)
                        .background(Color(hex: timer.colorHex).opacity(0.2))
                        .foregroundStyle(Color(hex: timer.colorHex))
                        .cornerRadius(DSRadius.sm)
                }
            }
            if isNamed {
                Text(duration)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// 언제 울리나. 종마다 한 칩, 색은 링의 그 종과 같다. 많으면 다음 줄로 넘어간다.
    @ViewBuilder
    private func alertChips(for timer: Timer) -> some View {
        let list = alerts(of: timer)
        if list.isEmpty {
            Text("No alerts")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            ChipFlow(spacing: DSSpacing.xs) {
                ForEach(list, id: \.self) { offset in
                    let color = SectionPalette.color(AlertPresets.bellSectionIndex(of: offset, among: Set(list)))
                    Label(AlertPresets.label(offset), systemImage: "bell.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(color.onGlass)
                        .padding(.horizontal, DSSpacing.sm)
                        .padding(.vertical, DSSpacing.xxs + 1)
                        .background(Capsule().fill(color.opacity(0.14)))
                }
            }
        }
    }

    /// 있을 때만 서는 줄들: 반복, 구간 이름(세션), 써 온 만큼.
    @ViewBuilder
    private func rowExtras(for timer: Timer) -> some View {
        let names = timer.sections.map(\.name).filter { !$0.isEmpty }
        VStack(alignment: .leading, spacing: DSSpacing.xxs) {
            if timer.rounds > 1 {
                Label(String(localized: "Repeats \(timer.rounds) times"), systemImage: "repeat")
            }
            if !names.isEmpty {
                Label(names.joined(separator: " · "), systemImage: FeatureLesson.session.symbol)
                    .lineLimit(1)
            }
            if let usage = usageText(for: timer) {
                Label(usage, systemImage: "clock.arrow.circlepath")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    /// "12번 · 마지막 사용 3일 전". 써 본 적 없으면 줄이 없다.
    private func usageText(for timer: Timer) -> String? {
        var parts: [String] = []
        if timer.usageCount > 0 { parts.append(String(localized: "\(timer.usageCount) times")) }
        if let last = timer.lastUsedAt {
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .full
            parts.append(String(format: String(localized: "Last active %@"),
                                formatter.localizedString(for: last, relativeTo: Date())))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func startEdit(_ timer: Timer) {
        editingTimer = timer
        editName = timer.displayName
        editLabel = timer.label
        editColorHex = timer.colorHex
    }

    /// M:SS 표기 (앱 전체 표기 통일)
    private func mmssText(_ sec: Int) -> String { TimeMapper.mmss(sec) }

    @ViewBuilder
    private func editSheet(for timer: Timer) -> some View {
        NavigationView {
            Form {
                Section(header: Text("Name")) {
                    TextField("Template Name", text: $editName)
                }

                Section(header: Text("Label")) {
                    TextField("e.g., Presentation, Mentoring, Meeting", text: $editLabel)
                }

                Section(header: Text("Label Color")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(Timer.presetColors.keys.sorted()), id: \.self) { label in
                                if let colorHex = Timer.presetColors[label] {
                                    colorButton(label: label, colorHex: colorHex)
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .navigationTitle("Edit Template")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        editingTimer = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        // 고치지 않았으면 저장값을 두어야 언어를 바꿔도 다시 번역된다.
                        if editName != timer.displayName { timer.name = editName }
                        timer.label = editLabel
                        timer.colorHex = editColorHex
                        do {
                            try context.save()
                        } catch {
                            print("❌ 템플릿 편집 저장 실패: \(error)")
                        }
                        editingTimer = nil
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func colorButton(label: String, colorHex: String) -> some View {
        Button {
            // 색만 선택 — 라벨 텍스트는 사용자가 입력한 값 유지
            editColorHex = colorHex
        } label: {
            VStack(spacing: DSSpacing.xs) {
                Circle()
                    .fill(Color(hex: colorHex))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .strokeBorder(editColorHex == colorHex ? Color.primary : Color.clear, lineWidth: 2)
                    )

                Text(label)
                    .font(DSFont.caption2)
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "\(label) color"))
        .accessibilityAddTraits(editColorHex == colorHex ? [.isSelected] : [])
    }

    private func toggleFavorite(_ timer: Timer) {
        withAnimation {
            timer.isFavorite.toggle()
            do {
                try context.save()
            } catch {
                print("❌ 즐겨찾기 저장 실패: \(error)")
            }
        }
    }

    private func delete(_ timer: Timer) {
        withAnimation {
            context.delete(timer)
            do {
                try context.save()
            } catch {
                print("❌ 템플릿 삭제 실패: \(error)")
            }
        }
    }

}

/// 칩을 왼쪽부터 놓고, 폭이 모자라면 다음 줄로 넘긴다.
private struct ChipFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: rows.map(\.width).max() ?? 0,
                      height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [(indices: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(indices: [Int], width: CGFloat, height: CGFloat)] = []
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if let last = rows.last, last.width + spacing + size.width <= width {
                rows[rows.count - 1] = (last.indices + [index], last.width + spacing + size.width, max(last.height, size.height))
            } else {
                rows.append(([index], size.width, size.height))
            }
        }
        return rows
    }
}

/// 즐겨찾기가 켜질 때만 별을 터뜨린다 — 꺼질 때와 처음 그릴 때는 터지지 않는다.
private struct FavoriteBurst: ViewModifier {
    let isOn: Bool
    @State private var count = 0

    func body(content: Content) -> some View {
        content
            .leeoBurst(trigger: count, symbol: "star.fill", color: .yellow)
            .onChange(of: isOn) { _, on in
                if on { count += 1 }
            }
    }
}
