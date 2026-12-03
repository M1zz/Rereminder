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
    let sectionName: String
    /// 이 구간의 길이(초)
    let sectionSeconds: Int
    /// 구간 길이를 대본 읽는 시간에 맞춘다(`ScriptTiming`). 도는 중이면 nil — 그때는 길이를 바꾸지 않는다.
    var onFitLength: ((Int) -> Void)?
    /// 링·카드와 같은 구간 색 — "이 글이 저 구간"이 이어지게.
    let color: Color
    @Binding var text: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var isFocused: Bool
    @State private var pace = ScriptTiming.Pace.current

    /// 눕힌 아이폰 — 높이가 400pt 남짓이라 키보드가 절반을 먹는다.
    private var isShort: Bool { verticalSizeClass == .compact }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                HStack(spacing: DSSpacing.sm) {
                    Circle()
                        .fill(color)
                        .frame(width: 10, height: 10)
                    Text(sectionName)
                        .font(DSFont.body.weight(.semibold))
                    Spacer()
                    Text(TimeMapper.mmss(sectionSeconds))
                        .font(DSFont.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, DSSpacing.lg)

                TextEditor(text: $text)
                    .focused($isFocused)
                    // 글 칸을 아래로 끌면 키보드가 내려간다 — 눕힌 화면에서 키보드가 시트를 덮으면 닫을 길이 이것뿐이다.
                    .scrollDismissesKeyboard(.interactively)
                    .frame(maxHeight: .infinity)
                    .font(DSFont.body)
                    .scrollContentBackground(.hidden)
                    .padding(DSSpacing.sm)
                    .background(
                        RoundedRectangle(cornerRadius: DSRadius.md)
                            .fill(Color.dsCard)
                    )
                    .padding(.horizontal, DSSpacing.lg)
                    .overlay(alignment: .topLeading) {
                        // TextEditor 에는 placeholder 가 없다
                        if text.isEmpty {
                            Text("What will you say in this section?")
                                .font(DSFont.body)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, DSSpacing.lg + DSSpacing.sm + 5)
                                .padding(.top, DSSpacing.sm + 8)
                                .allowsHitTesting(false)
                        }
                    }

                if readingSeconds > 0 { timingLine }

                // 눕힌 화면에서는 뺀다 — 그 한 줄만큼 글 칸이 줄었다.
                if !isShort && readingSeconds == 0 {
                    Text("This shows on screen while you run the session, when this section's turn comes.")
                        .font(DSFont.caption)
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
                        .accessibilityLabel(Text("Done"))
                }
            }
            // ⚠️ 눕힌 화면에서는 키보드를 저절로 올리지 않는다. 올리면 시트가 키보드에 덮여 글 칸이 한 줄로 찌그러지고
            //    아래로 밀어 닫을 자리도 없어, 시트가 "이상하게 떠서 닫을 수 없다"로 읽혔다(2026-12-03). 쓰려면 칸을 누른다.
            .onAppear { if !isShort { isFocused = true } }
        }
    }

    // MARK: - 읽는 시간

    private var readingSeconds: Int { ScriptTiming.seconds(for: text, pace: pace) }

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
                    .font(.body.monospacedDigit())
                Spacer(minLength: 0)
                Menu {
                    Picker(selection: $pace) {
                        Text("Slow").tag(ScriptTiming.Pace.slow)
                        Text("Normal").tag(ScriptTiming.Pace.normal)
                        Text("Fast").tag(ScriptTiming.Pace.fast)
                    } label: { EmptyView() }
                } label: {
                    Image(systemName: "speedometer")
                        .font(.body)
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
                if let onFitLength, abs(gap) >= 10, let fitted = ScriptTiming.fittedLength(for: text, pace: pace) {
                    Button {
                        onFitLength(fitted)
                    } label: {
                        Text("Set to \(TimeMapper.mmss(fitted))")
                            .font(.body.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }
            }
            .font(.body)
        }
        .padding(.horizontal, DSSpacing.lg)
        .padding(.bottom, DSSpacing.sm)
        .onChange(of: pace) { _, newValue in ScriptTiming.Pace.current = newValue }
    }
}
