//
//  SectionScriptSheet.swift
//  Rereminder
//
//  구간에 **말할 것**을 적어 두는 자리 — 대본·메모.
//
//  왜 시트인가: 구간 카드 안에 여러 줄 입력을 넣으면 카드가 화면 절반을 먹고, 키보드가 올라올
//  때마다 목록이 출렁인다. 글은 길어질 수 있는 것이라 제 화면을 주는 편이 낫다.
//
//  이 글은 발표 중 화면(`PresentationDisplayView`)에 그 구간 차례가 되면 뜬다.
//

import SwiftUI

struct SectionScriptSheet: View {
    /// 시트 안에서 넘겨 볼 구간 한 칸
    struct Section: Identifiable, Equatable {
        let index: Int
        let name: String
        /// 이 구간의 길이(초)
        let seconds: Int
        var id: Int { index }
    }

    /// 넘겨 볼 수 있는 구간들(순서대로). 처음 연 구간은 `startIndex`.
    let sections: [Section]
    let startIndex: Int
    /// 구간 번호 → 그 구간의 글
    let text: (Int) -> Binding<String>
    /// 구간 길이를 대본 읽는 시간에 맞춘다(`ScriptTiming`). (구간 번호, 초). 도는 중이면 nil — 그때는 길이를 바꾸지 않는다.
    var onFitLength: ((Int, Int) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var isFocused: Bool
    @State private var pace = ScriptTiming.Pace.current
    @State private var currentIndex: Int?
    /// 맥의 보기 ▸ 글자 크게 · 작게(`MacTextSize`) — 시트는 따로 뜨는 창이라 본 화면의 배율이 닿지 않는다.
    @AppStorage(MacTextSize.key) private var macTextStep = MacTextSize.defaultStep

    /// 눕힌 아이폰 — 높이가 400pt 남짓이라 키보드가 절반을 먹는다.
    private var isShort: Bool { verticalSizeClass == .compact }

    private var isMac: Bool {
        #if targetEnvironment(macCatalyst)
        true
        #else
        false
        #endif
    }

    /// 본문 글꼴. 맥은 본문이 13pt 에 묶여 있어(Dynamic Type 을 무시한다) 배율로 직접 키운다.
    private var bodyFont: Font {
        isMac ? .system(size: 13 * MacTextSize.scale(forStep: macTextStep)) : DSFont.body
    }

    /// 글 칸 글꼴 — 맥은 오래 앉아 쓰는 자리라 본문보다 한 단계 크게.
    private var editorFont: Font {
        isMac ? .system(size: 16 * MacTextSize.scale(forStep: macTextStep)) : DSFont.body
    }

    private var position: Int {
        let index = currentIndex ?? startIndex
        return sections.firstIndex { $0.index == index } ?? 0
    }

    private var section: Section {
        sections.isEmpty ? Section(index: startIndex, name: "", seconds: 0) : sections[position]
    }

    /// 링·카드와 같은 구간 색 — "이 글이 저 구간"이 이어지게.
    private var color: Color { SectionPalette.color(section.index) }
    private var sectionSeconds: Int { section.seconds }
    private var binding: Binding<String> { text(section.index) }
    private var currentText: String { binding.wrappedValue }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                header

                TextEditor(text: binding)
                    .focused($isFocused)
                    // 글 칸을 아래로 끌면 키보드가 내려간다 — 눕힌 화면에서 키보드가 시트를 덮으면 닫을 길이 이것뿐이다.
                    #if !os(visionOS)
                    .scrollDismissesKeyboard(.interactively)   // visionOS 에는 없다(빌드가 깨진다)
                    #endif
                    .frame(maxHeight: .infinity)
                    .font(editorFont)
                    // 맥은 오래 앉아 쓰는 자리라 줄 사이를 띄워 읽기 편하게
                    .lineSpacing(isMac ? 6 : 2)
                    .scrollContentBackground(.hidden)
                    .padding(DSSpacing.sm)
                    .background(
                        RoundedRectangle(cornerRadius: DSRadius.md)
                            .fill(Color.dsCard)
                    )
                    .padding(.horizontal, DSSpacing.lg)
                    .overlay(alignment: .topLeading) {
                        // TextEditor 에는 placeholder 가 없다
                        if currentText.isEmpty {
                            Text("What will you say in this section?")
                                .font(editorFont)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, DSSpacing.lg + DSSpacing.sm + 5)
                                .padding(.top, DSSpacing.sm + 8)
                                .allowsHitTesting(false)
                        }
                    }
                    // 구간을 넘기면 글 칸을 새로 세운다 — 커서·스크롤이 앞 구간 자리에 남지 않게.
                    .id(section.index)

                if readingSeconds > 0 { timingLine }

                // 눕힌 화면에서는 뺀다 — 그 한 줄만큼 글 칸이 줄었다.
                if !isShort && readingSeconds == 0 {
                    Text("This shows on screen while you run the session, when this section's turn comes.")
                        .font(bodyFont)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, DSSpacing.lg)
                        .padding(.bottom, DSSpacing.sm)
                }
            }
            .padding(.top, isShort ? DSSpacing.xs : DSSpacing.md)
            .navigationTitle(Text("Script"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    // 글은 쓰는 대로 저장된다. ✓ 는 닫기다.
                    Button { dismiss() } label: { Image(systemName: "checkmark") }
                        .keyboardShortcut(.return, modifiers: .command)
                        .accessibilityLabel(Text("Done"))
                }
            }
            // Esc 로도 닫는다(맥·키보드). 글은 이미 저장돼 있다.
            .background {
                Button("") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
            // ⚠️ 눕힌 화면에서는 키보드를 저절로 올리지 않는다. 올리면 시트가 키보드에 덮여 글 칸이 한 줄로 찌그러지고
            //    아래로 밀어 닫을 자리도 없어, 시트가 "이상하게 떠서 닫을 수 없다"로 읽혔다(2026-12-03). 쓰려면 칸을 누른다.
            .onAppear { if !isShort { isFocused = true } }
        }
        #if targetEnvironment(macCatalyst)
        // 맥은 오래 앉아 쓰는 자리다 — 시트를 넉넉하게 연다.
        .presentationSizing(.page)
        #endif
    }

    // MARK: - 머리 줄 (구간 넘기기)

    private var header: some View {
        HStack(spacing: DSSpacing.sm) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(section.name)
                .font(bodyFont.weight(.semibold))
                .lineLimit(1)
            Text(TimeMapper.mmss(sectionSeconds))
                .font(bodyFont.monospacedDigit())
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if sections.count > 1 {
                Text(verbatim: "\(position + 1) / \(sections.count)")
                    .font(bodyFont.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Button { move(-1) } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 36, height: 36)
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(position == 0)
                .accessibilityLabel(Text("Previous Section"))
                Button { move(+1) } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 36, height: 36)
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(position >= sections.count - 1)
                .accessibilityLabel(Text("Next Section"))
            }
        }
        .font(bodyFont)
        .padding(.horizontal, DSSpacing.lg)
    }

    private func move(_ step: Int) {
        let next = position + step
        guard sections.indices.contains(next) else { return }
        currentIndex = sections[next].index
        if !isShort { isFocused = true }
    }

    // MARK: - 읽는 시간

    private var readingSeconds: Int { ScriptTiming.seconds(for: currentText, pace: pace) }

    /// "읽는 데 약 3:20 · 1:40 남아요" + 말 빠르기 + 구간을 대본에 맞추기.
    private var timingLine: some View {
        let reading = readingSeconds
        let gap = sectionSeconds - reading
        return VStack(alignment: .leading, spacing: DSSpacing.xs) {
            HStack(spacing: DSSpacing.sm) {
                Image(systemName: "waveform")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("About \(TimeMapper.mmss(reading)) to read aloud")
                    .font(bodyFont.monospacedDigit())
                Spacer(minLength: 0)
                Menu {
                    Picker(selection: $pace) {
                        Text("Slow").tag(ScriptTiming.Pace.slow)
                        Text("Normal").tag(ScriptTiming.Pace.normal)
                        Text("Fast").tag(ScriptTiming.Pace.fast)
                    } label: { EmptyView() }
                } label: {
                    Image(systemName: "speedometer")
                        .font(bodyFont)
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel(Text("Speaking pace"))
            }
            HStack(spacing: DSSpacing.sm) {
                // 넘치면 주황, 남으면 회색 — 몇 초 차이는 맞는 것으로 본다(어림이다).
                if abs(gap) < 10 {
                    Text("Fits this section")
                        .foregroundStyle(DSColor.positive)
                } else if gap < 0 {
                    Text("\(TimeMapper.mmss(-gap)) over this section")
                        .foregroundStyle(DSColor.negativeSoft)
                } else {
                    Text("\(TimeMapper.mmss(gap)) to spare")
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if let onFitLength, abs(gap) >= 10, let fitted = ScriptTiming.fittedLength(for: currentText, pace: pace) {
                    Button {
                        onFitLength(section.index, fitted)
                    } label: {
                        Text("Set to \(TimeMapper.mmss(fitted))")
                            .font(bodyFont.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }
            }
            .font(bodyFont)
        }
        .padding(.horizontal, DSSpacing.lg)
        .padding(.bottom, DSSpacing.sm)
        .onChange(of: pace) { _, newValue in ScriptTiming.Pace.current = newValue }
    }
}
