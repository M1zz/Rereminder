//
//  BlankStartIntro.swift
//  Rereminder
//
//  **첫 실행의 그림.** 하얀 화면에서 타이머가 돈다.
//
//  끝에서야 울리는 타이머 → "울리면 이미 실패한 거예요" → 예비 알림이 있는 타이머.
//  설정에서 다시 볼 때도 이 화면이다.
//
//  ⚠️ 여기서 "어디에 쓰나요"를 묻지 않는다(제보 2026-12-21) — 무슨 앱인지 보기도 전이다.
//     그 질문은 해 보기까지 마친 뒤에 온다(`OccasionQuestion`).
//
//  ⚠️ 진짜 타이머가 아니다(`OnboardingDemoTimer`) — 알림도 Live Activity 도 건드리지 않는다.
//  ⚠️ 장면이 멈추면 버튼을 내고 기다린다. 저절로 다음 장면이나 해 보기(`BlankStartPractice`)로 넘어가지 않는다.
//  ⚠️ 둘째 장면은 `Pacing.slowNearAlerts` 다. 빈 구간만 빨리 감고 종이 울리는 앞뒤는 실제 속도로 보여 준다.
//     한 배속으로 줄이면 종 두 번이 숫자에 묻혀 정신없이 지나간다.
//  ⚠️ 동작 줄이기를 켠 사람에게는 움직임 없이 마지막 장면과 문장을 바로 보여 준다.
//

import SwiftUI
import LeeoKit

struct BlankStartIntro: View {
    /// 끝 버튼 제목. 첫 실행에서는 해 보기로 넘어가므로 "다음"이다.
    var buttonTitle = String(localized: "Next")
    let onFinish: () -> Void

    /// 15분에 5분 전·1분 전. 종 사이가 충분히 벌어져야 빨리 감기와 실제 속도가 번갈아 보인다.
    private static let total = 900
    private static let alerts = [300, 60]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 가로로 눕힌 아이폰은 높이가 400pt 남짓이다. 그때는 글과 원을 옆으로 나란히 둔다.
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    @StateObject private var plain = OnboardingDemoTimer(totalSeconds: total, alerts: [], demoSeconds: 2.5)
    @StateObject private var alerted = OnboardingDemoTimer(totalSeconds: total, alerts: alerts,
                                                           pacing: .slowNearAlerts)

    /// 첫 장면의 원은 비어 있다가 차오른다. 찬 길을 거꾸로 줄어드는 것을 바로 이어서 본다.
    @State private var ringFill: CGFloat = 0
    @State private var caption = ""
    @State private var showCaption = false
    @State private var showBells = false
    @State private var finished = false
    /// 앞 장면이 끝나 사람이 "다음"을 누르길 기다리는 중
    @State private var awaitingNext = false
    @State private var scene: Task<Void, Never>?

    private enum Line {
        static var onlyAtEnd: String { String(localized: "Most timers only ring at the end") }
        static var alreadyFailed: String { String(localized: "When the timer rings, you've already failed to keep time") }
        static var needHeadsUp: String { String(localized: "To stay on time, you need a heads-up before the end") }
        static var wrapUp: String { String(localized: "Time to start wrapping up") }
        static var lastBit: String { String(localized: "Just finish what you're on") }
        static var onTime: String { String(localized: "So you can finish on time") }
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(.systemBackground).ignoresSafeArea()

            scenes

            if !finished {
                Button(action: onFinish) {
                    Text("Skip")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .padding(DSSpacing.xl)
            }
        }
        // 첫 실행 그림은 시트가 아니라 화면을 덮어 그려 LeeoKit 이 못 알아챈다 — 이번 실행에는 리뷰 · 응원 같은 물음을 띄우지 않는다.
        .onAppear { LeeoPromptStage.shared.quietAsks() }
        .task {
            await run()
            #if DEBUG
            // 화면 확인용: `-introAutoplay YES` 로 두 장면을 이어서 돌린다(누를 손이 없는 시뮬레이터 캡처).
            guard UserDefaults.standard.bool(forKey: "introAutoplay"), awaitingNext else { return }
            await wait(1_500)
            showSecondScene()
            #endif
        }
        .onDisappear {
            scene?.cancel()
            plain.stop()
            alerted.stop()
        }
    }

    private var scenes: some View {
        Group {
            if isCompactHeight {
                HStack(spacing: DSSpacing.xxl) {
                    VStack(spacing: DSSpacing.lg) {
                        Spacer(minLength: 0)
                        words
                        Spacer(minLength: 0)
                        startButton
                    }
                    .frame(maxWidth: .infinity)
                    stage(size: 190)
                        .frame(maxWidth: .infinity)
                }
            } else {
                VStack(spacing: 0) {
                    Spacer()
                    VStack(spacing: DSSpacing.lg) {
                        words
                        stage(size: 230)
                    }
                    Spacer()
                    startButton
                }
            }
        }
        .padding(.horizontal, DSSpacing.xl)
        .padding(.bottom, isCompactHeight ? DSSpacing.lg : DSSpacing.xxl)
        .padding(.top, isCompactHeight ? DSSpacing.lg : 0)
    }

    private var words: some View {
        Text(caption)
            .font(.title2.weight(.bold))
            .multilineTextAlignment(.center)
            .opacity(showCaption ? 1 : 0)
            .offset(y: showCaption ? 0 : 8)
            .frame(minHeight: 96)
            .accessibilityLabel([Line.onlyAtEnd, Line.alreadyFailed, Line.needHeadsUp, Line.onTime]
            .joined(separator: " "))
    }

    private func stage(size: CGFloat) -> some View {
        // 같은 자리의 같은 원이다. 뷰를 갈아 끼우면 두 원이 겹쳐 녹으면서 깨져 보인다.
        DemoStage(demo: showBells ? alerted : plain, size: size, fill: ringFill)
            .frame(height: size + DemoStage.bannerSpace)
    }

    private var isButtonShown: Bool { awaitingNext || finished }

    private var startButton: some View {
        Button(action: awaitingNext ? showSecondScene : onFinish) {
            Text(awaitingNext ? String(localized: "Next") : buttonTitle)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DSSpacing.lg)
                .background(Capsule().fill(Color.accentColor))
        }
        .opacity(isButtonShown ? 1 : 0)
        .offset(y: isButtonShown ? 0 : 8)
        .disabled(!isButtonShown)
        .accessibilityHidden(!isButtonShown)
    }

    // MARK: - 순서

    private func say(_ text: String) async {
        withAnimation(.easeOut(duration: 0.25)) { showCaption = false }
        await wait(250)
        caption = text
        withAnimation(.easeOut(duration: 0.4)) { showCaption = true }
    }

    private func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    /// 남은 시간이 그 지점에 닿을 때까지 기다린다. 화면을 떠나 멈춘 타이머를 영영 기다리지 않는다.
    private func waitUntil(_ demo: OnboardingDemoTimer, reaches remaining: Double) async {
        while demo.remaining > remaining, !Task.isCancelled { await wait(40) }
    }

    private func run() async {
        guard !reduceMotion else {
            caption = Line.needHeadsUp
            showCaption = true
            ringFill = 1
            showBells = true
            finished = true
            return
        }
        await wait(300)
        withAnimation(.linear(duration: 0.8)) { ringFill = 1 }
        await wait(800)
        await say(Line.onlyAtEnd)
        await wait(700)
        plain.start()
        await waitUntil(plain, reaches: 0)
        await wait(200)
        await say(Line.alreadyFailed)
        await wait(600)
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.35)) { awaitingNext = true }
    }

    private func showSecondScene() {
        withAnimation(.easeOut(duration: 0.2)) { awaitingNext = false }
        scene = Task { await runSecondScene() }
    }

    private func runSecondScene() async {
        await say(Line.needHeadsUp)
        showBells = true
        await wait(1_400)
        alerted.start()
        // 종이 울릴 때마다 그 알림으로 무엇을 하게 되는지 말한다. 울리기만 하면 쓸모가 안 보인다.
        await waitUntil(alerted, reaches: Double(Self.alerts[0]))
        await say(Line.wrapUp)
        await waitUntil(alerted, reaches: Double(Self.alerts[1]))
        await say(Line.lastBit)
        await waitUntil(alerted, reaches: 0)
        await say(Line.onTime)
        await wait(900)
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.35)) { finished = true }
    }
}
