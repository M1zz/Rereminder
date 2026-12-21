//
//  BlankStartPractice.swift
//  Rereminder
//
//  **첫 실행의 해 보기.** 그림을 본 뒤 종을 직접 옮기고 시작을 눌러, 자기가 고른 자리에서 우는 것을 본다.
//  그다음 링을 두 번 눌러 종을 더하고, 종을 두 번 눌러 지운다(전부 지워도 된다). 둘 다 화면에 보이지 않는 손짓이다.
//
//  ⚠️ 진짜 타이머가 아니다(`OnboardingDemoTimer`). 끝나면 고른 자리만 진짜 다이얼에 올린다.
//  ⚠️ 드래그 산술은 `DialDragTracker` 하나만 쓴다. 다이얼을 새로 계산하지 말 것.
//  ⚠️ VoiceOver 는 끌 수 없으므로 조절 동작(위아래 쓸기)으로 같은 일을 한다.
//

import SwiftUI

struct BlankStartPractice: View {
    /// 남은 알림 지점(초)들을 넘긴다. 다 지웠으면 빈 배열, 건너뛰면 nil.
    let onFinish: ([Int]?) -> Void

    /// 옮기고 시작 → 보기 → **두 번 눌러 더하기** → **두 번 눌러 지우기**(전부 지워도 된다) → 끝.
    /// 더하기·지우기는 화면에 보이지 않는 손짓이라 여기서 한 번씩 해 보게 한다.
    /// ⚠️ 단계는 **안내 문장**만 바꾼다. 종 끌기와 시작은 보는 동안만 빼고 언제나 된다 —
    ///    단계마다 한 손짓만 받던 시절에는 "눌러도 아무 일도 없는 모형"으로 읽혔다(제보 2026-12-08).
    private enum Step { case drag, watch, add, remove, done }
    private static let total = 600
    private static let coordinateName = "blankStart.practice"

    /// 가로로 눕힌 아이폰에서는 원을 줄이고, 안내 한 줄과 시작 버튼을 원 옆에 둔다.
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var isCompactHeight: Bool { verticalSizeClass == .compact }
    /// 화면 높이(안전 영역 안쪽). 작은 아이폰에서는 원을 줄여야 아래 버튼이 화면 안에 선다.
    @State private var screenHeight: CGFloat = 800
    /// 세로에서 원 말고 쓰는 높이: 문장(96) + 배너 자리 + 안내 한 줄 + 시작 버튼 + 아래 버튼 + 간격들.
    private static let portraitChrome: CGFloat = 450
    private var ringSize: CGFloat {
        isCompactHeight ? 190 : max(170, min(260, screenHeight - Self.portraitChrome))
    }

    @State private var step: Step = .drag
    /// 보기가 끝나면 돌아갈 단계. 처음 본 뒤에는 더하기, 그 뒤에 다시 돌려 보면 있던 자리다.
    @State private var stepAfterWatch: Step = .add
    /// 종들(종료까지 남은 초). 처음에는 하나다.
    @State private var bells: [Int] = [60]
    /// 종을 한 번이라도 옮겼나. 옮겼으면 문장이 시작을 누르라고 말한다.
    @State private var didMove = false
    @State private var tracker = DialDragTracker()
    /// 지금 끄는 종의 자리(`bells` 의 번호).
    @State private var dragIndex: Int?
    /// 이번 끌기는 종을 잡지 못했다. 손을 뗄 때까지 무시한다.
    @State private var dragMissed = false
    /// 두 번 누르기가 빗나간 횟수. 바뀔 때마다 원이 고개를 젓는다.
    @State private var missCount = 0
    @State private var demo: OnboardingDemoTimer?

    private var line: String {
        switch step {
        case .drag: return didMove
            ? String(localized: "Now press start")
            : String(localized: "Drag the bell to when you want a heads-up")
        case .watch: return String(localized: "It's sped up. Watch for the bell")
        case .add: return String(localized: "Double-tap the ring to add an alert.")
        case .remove: return bells.isEmpty
            ? String(localized: "All removed. Double-tap the ring to add one back.")
            : String(localized: "Double-tap a bell to remove it. You can remove them all.")
        case .done: return String(localized: "The real timer is set up the same way")
        }
    }

    private var isActing: Bool { step == .add || step == .remove }
    /// 시작 버튼이 보이는 단계. 보는 동안과 맨 끝(진짜 타이머로 가는 자리)에서만 물러난다.
    private var canRun: Bool { step == .drag || isActing }

    var body: some View {
        // 더하기·지우기는 해 보지 않아도 넘어갈 수 있다. 손짓을 못 찾은 사람이 갇히면 안 된다.
        LessonShell(line: line, isDone: isActing || step == .done,
                    doneTitle: step == .done ? String(localized: "Get Started") : String(localized: "Next"),
                    alwaysSkippable: isActing, scrollsStageWhenCompact: false,
                    onDone: advance,
                    // 더하기까지 왔으면 종은 이미 골랐다. 여기서 건너뛰어도 남은 종은 다이얼에 올린다.
                    onSkip: { onFinish(isActing ? bells.sorted(by: >) : nil) }) {
            // 세로는 위아래로, 가로는 원 옆에 안내와 시작 버튼을 둔다(높이가 모자라다).
            let layout = isCompactHeight
                ? AnyLayout(HStackLayout(spacing: DSSpacing.xl))
                : AnyLayout(VStackLayout(spacing: DSSpacing.xl))
            layout {
                if let demo {
                    DemoStage(demo: demo, size: ringSize) { finishWatch() }
                } else {
                    // 무대의 배너 자리(`DemoStage`)와 같은 몫을 비워, 시작해도 원이 움직이지 않게 한다
                    dial.padding(.top, DemoStage.bannerSpace)
                }
                VStack(spacing: DSSpacing.xl) {
                    Text(summary)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    LessonPlayButton(action: run)
                        .opacity(canRun ? 1 : 0)
                        .disabled(!canRun)
                        .accessibilityHidden(!canRun)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: step)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { screenHeight = $0 }
    }

    private var summary: String {
        // 끄는 동안의 1초 단위 값은 놓으면 맞춰질 10초 단위로 읽는다. 그대로 읽으면 숫자가 쉴 새 없이 바뀐다.
        let list = bells.map(Self.snapped).sorted(by: >)
        guard !list.isEmpty else { return String(localized: "No alerts") }
        let joined = ListFormatter.localizedString(byJoining: list.map { TimeMapper.durationText($0) })
        return String(localized: "You'll get a heads-up with \(joined) left")
    }

    private var center: CGPoint { CGPoint(x: ringSize / 2, y: ringSize / 2) }

    private var dial: some View {
        OnboardingDemoRing(totalSeconds: Self.total, alerts: bells,
                           elapsed: 0, size: ringSize)
            .coordinateSpace(name: Self.coordinateName)
            .contentShape(Circle().inset(by: -24))
            .gesture(drag)
            .simultaneousGesture(doubleTap, isEnabled: isActing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(line)
            .accessibilityValue(summary)
            .accessibilityAdjustableAction { direction in
                guard let first = bells.indices.first else { return }
                move(first, to: bells[first] + (direction == .increment ? 60 : -60))
            }
            // VoiceOver 는 링의 한 자리를 골라 두 번 누를 수 없다. 같은 일을 동작 하나씩으로 한다.
            .accessibilityAction(named: Text("Add an alert")) {
                guard isActing, let free = (1...9).map({ $0 * 60 }).first(where: { !bells.contains($0) }) else { return }
                add(free)
            }
            .accessibilityAction(named: Text("Remove an alert")) {
                guard step == .remove, let last = bells.last else { return }
                remove(last)
            }
            .animation(.easeOut(duration: 0.2), value: bells)
            .modifier(HeadShake(animatableData: CGFloat(missCount)))
    }

    private func angle(of bell: Int) -> Double { Double(bell) / Double(Self.total) * 360 }

    /// 그 자리에서 가장 가까운 종과, 거기까지의 각도 차.
    private func nearestBell(to tapped: Double) -> (index: Int, gap: Double)? {
        bells.indices
            .map { index -> (index: Int, gap: Double) in
                let gap = abs(tapped - angle(of: bells[index])).truncatingRemainder(dividingBy: 360)
                return (index, min(gap, 360 - gap))
            }
            .min { $0.gap < $1.gap }
    }

    /// 링 근처인가. 가운데(숫자)를 누른 것은 종을 만지려던 것이 아니다.
    private func isNearRing(_ location: CGPoint) -> Bool {
        hypot(location.x - center.x, location.y - center.y) >= ringSize / 4
    }

    /// 본 화면과 같은 손짓: **종 위**를 두 번 누르면 지우고(지우기 단계), **빈 링**을 두 번 누르면 그 자리에 더한다.
    /// 지우기 단계에서도 빈 링을 누르면 더해진다 — 전부 지운 뒤 되돌아갈 길이 있어야 한다.
    /// ⚠️ 링을 눌렀는데 더할 수 없는 자리면 **말없이 넘기지 않고** 원이 고개를 젓는다.
    private var doubleTap: some Gesture {
        SpatialTapGesture(count: 2, coordinateSpace: .named(Self.coordinateName))
            .onEnded { value in
                guard isNearRing(value.location) else { return }
                let tapped = TimeMapper.ringAngle(at: value.location, center: center)
                let nearest = nearestBell(to: tapped)
                if step == .remove, let nearest, nearest.gap <= 25 {
                    remove(bells[nearest.index])
                    return
                }
                // 종과 너무 가까우면 더하지 않는다(두 종이 겹쳐 집을 수 없다)
                let seconds = Int((tapped / 360 * Double(Self.total) / 60).rounded()) * 60
                guard seconds > 0, seconds < Self.total, (nearest?.gap ?? 360) > 15 else {
                    miss()
                    return
                }
                add(seconds)
            }
    }

    private func miss() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        #endif
        guard !reduceMotion else { return }
        withAnimation(.linear(duration: 0.35)) { missCount += 1 }
    }

    /// 보기가 끝났다. 처음이면 더하기를 해 보게 하고, 다시 돌려 본 것이면 있던 단계로 돌아간다.
    private func finishWatch() {
        demo = nil
        step = stepAfterWatch
    }

    private func add(_ seconds: Int) {
        guard !bells.contains(seconds) else { return }
        bells.append(seconds)
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    private func remove(_ seconds: Int) {
        bells.removeAll { $0 == seconds }
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    /// 종 끌기. 보는 동안만 빼고 어느 단계에서나 된다.
    /// 종이 하나뿐인 첫 단계는 원 어디를 잡아도 그 종이 따라오고(바로 반응한다), 종이 여럿일 수 있는
    /// 그 뒤로는 잡은 자리의 종만 끈다 — 조금 움직여야 끌기로 쳐서 두 번 누르기를 먹지 않는다.
    private var drag: some Gesture {
        DragGesture(minimumDistance: step == .drag ? 0 : 10, coordinateSpace: .named(Self.coordinateName))
            .onChanged { value in
                if !tracker.isActive {
                    guard !dragMissed else { return }
                    guard let index = grabbedBell(at: value.startLocation) else {
                        dragMissed = true
                        return
                    }
                    dragIndex = index
                    tracker.begin(at: value.startLocation, center: center, knobAngle: angle(of: bells[index]))
                }
                guard let dragIndex else { return }
                let angle = tracker.update(to: value.location, center: center, maxAngle: 360)
                // 끄는 동안은 손끝을 그대로 따라간다(1초 = 0.6°). 분 단위로 끊으면 10분 원에서 36°씩 뚝뚝 건너뛰었다.
                move(dragIndex, to: Int((angle / 360 * Double(Self.total)).rounded()))
            }
            .onEnded { _ in
                if let dragIndex { settle(dragIndex) }
                tracker.end()
                dragIndex = nil
                dragMissed = false
            }
    }

    private func grabbedBell(at location: CGPoint) -> Int? {
        if step == .drag { return bells.indices.first }
        guard isNearRing(location),
              let nearest = nearestBell(to: TimeMapper.ringAngle(at: location, center: center)),
              nearest.gap <= 30 else { return nil }
        return nearest.index
    }

    /// 화면은 사람이 눌러야 넘어간다. 종을 옮겼다고 저절로 다음 단계로 가지 않는다.
    private func advance() {
        switch step {
        case .add: step = .remove
        case .remove: step = .done
        case .done: onFinish(bells.sorted(by: >))
        case .drag, .watch: break
        }
    }

    /// 끄는 동안의 자리(1초 단위). 놓으면 `settle` 이 본 다이얼과 같은 10초 단위로 맞춘다.
    private func move(_ index: Int, to seconds: Int) {
        guard bells.indices.contains(index) else { return }
        let target = max(60, min(Self.total - 60, seconds))
        // 다른 종 바로 옆으로는 가지 않는다(겹치면 둘 다 집을 수 없다)
        guard target != bells[index],
              !bells.indices.contains(where: { $0 != index && abs(bells[$0] - target) < 30 }) else { return }
        let tickChanged = Self.snapped(target) != Self.snapped(bells[index])
        setBell(index, to: target)
        didMove = true
        #if os(iOS)
        // 딸깍은 값이 바뀔 때만이다. 움직일 때마다 울리면 손이 저리다.
        if tickChanged { UISelectionFeedbackGenerator().selectionChanged() }
        #endif
    }

    private static func snapped(_ seconds: Int) -> Int { Int((Double(seconds) / 10).rounded()) * 10 }

    /// 손을 뗐다. 10초 단위로 맞춘다(많아야 3° 라 튀어 보이지 않는다).
    private func settle(_ index: Int) {
        guard bells.indices.contains(index) else { return }
        let target = Self.snapped(bells[index])
        guard target != bells[index], !bells.contains(target) else { return }
        setBell(index, to: target)
    }

    /// 종의 id 가 초라서, 그냥 바꾸면 옛 종이 녹고 새 종이 피어난다. 끄는 동안은 바로 따라와야 한다.
    private func setBell(_ index: Int, to seconds: Int) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { bells[index] = seconds }
    }

    private func run() {
        guard canRun else { return }
        stepAfterWatch = step == .drag ? .add : step
        step = .watch
        let timer = OnboardingDemoTimer(totalSeconds: Self.total, alerts: bells, pacing: .slowNearAlerts)
        demo = timer
        timer.start()
    }
}

/// 안 되는 자리를 눌렀을 때 좌우로 짧게 젓는다. `animatableData` 가 1 늘 때마다 한 번이다.
private struct HeadShake: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 6 * sin(animatableData * .pi * 4), y: 0))
    }
}

// MARK: - 수업들이 함께 쓰는 조각

/// 하얀 화면 + 위의 한 줄 + 가운데 무대 + 끝나면 나오는 버튼. 첫 실행과 수업이 같은 모양이다.
struct LessonShell<Stage: View>: View {
    let line: String
    let isDone: Bool
    let doneTitle: String
    /// 버튼이 떠 있어도 건너뛰기를 함께 둔다(아직 끝난 단계가 아닐 때).
    var alwaysSkippable = false
    /// 무대가 화면보다 길면 밀 수 있게 한다(가로·세로 모두). 무대 안에서 끄는 조작이 있으면 끈다(해 보기의 종) —
    /// 그쪽은 원 크기를 화면 높이에 맞춰 넘치지 않게 한다.
    var scrollsStageWhenCompact = true
    let onDone: () -> Void
    let onSkip: () -> Void
    @ViewBuilder let stage: Stage

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(.systemBackground).ignoresSafeArea()
            Group {
                if isCompactHeight {
                    // 가로: 왼쪽에 문장과 버튼, 오른쪽에 무대. 위아래로 쌓으면 원이 화면 밖으로 나간다.
                    HStack(spacing: DSSpacing.xl) {
                        VStack(spacing: DSSpacing.lg) {
                            Spacer(minLength: 0)
                            lineText
                            Spacer(minLength: 0)
                            doneButton
                        }
                        .containerRelativeFrame(.horizontal) { width, _ in width * 0.38 }
                        Group {
                            if scrollsStageWhenCompact {
                                ScrollView { stage.frame(maxWidth: .infinity) }
                                    .scrollBounceBehavior(.basedOnSize)
                            } else {
                                stage
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.top, DSSpacing.lg)
                } else if scrollsStageWhenCompact {
                    // 세로에서도 무대가 화면보다 길면 민다. 예전에는 넘친 만큼 묶음 전체가 위로 밀려
                    // **맨 위 안내 문장이 화면 밖으로 잘렸다**(세션 수업: 구간 셋 + 시작 버튼). 버튼은 늘 아래에 고정.
                    VStack(spacing: 0) {
                        ScrollView {
                            VStack(spacing: DSSpacing.xxl) {
                                lineText.frame(minHeight: 96)
                                stage
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, DSSpacing.xxl)
                            .padding(.bottom, DSSpacing.lg)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicators(.hidden)
                        doneButton
                    }
                } else {
                    VStack(spacing: 0) {
                        // ⚠️ 위에서부터 고정이다. 가운데 정렬이면 아래에 버튼 하나만 생겨도 원이 움직인다.
                        // 위 여백은 남는 만큼만 쓴다(최대 72). 고정이면 작은 화면에서 아래 버튼이 화면 밖으로 밀린다.
                        // 아래 Spacer 보다 먼저 채워져, 자리가 넉넉한 화면에서는 예전과 같은 자리에 선다.
                        Spacer(minLength: DSSpacing.lg)
                            .frame(maxHeight: 72)
                            .layoutPriority(1)
                        VStack(spacing: DSSpacing.xxl) {
                            lineText.frame(minHeight: 96)
                            stage
                        }
                        Spacer(minLength: 0)
                        doneButton
                    }
                }
            }
            .padding(.horizontal, DSSpacing.xl)
            .padding(.bottom, isCompactHeight ? DSSpacing.lg : DSSpacing.xxl)

            if !isDone || alwaysSkippable {
                Button(action: onSkip) {
                    Text("Skip")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .padding(DSSpacing.xl)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: line)
        .animation(.easeOut(duration: 0.3), value: isDone)
    }

    private var lineText: some View {
        Text(line)
            .font(.title2.weight(.bold))
            .multilineTextAlignment(.center)
            .id(line)
            .transition(.opacity)
    }

    private var doneButton: some View {
        Button(action: onDone) {
            Text(doneTitle)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompactHeight ? DSSpacing.md : DSSpacing.lg)
                .background(Capsule().fill(Color.accentColor))
        }
        .opacity(isDone ? 1 : 0)
        .disabled(!isDone)
        .accessibilityHidden(!isDone)
    }
}

struct LessonPlayButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "play.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Color.accentColor))
        }
        .accessibilityLabel(String(localized: "Start"))
    }
}

/// 장난감 타이머를 보는 무대: 링과 울릴 때 뜨는 배너.
/// ⚠️ 관찰은 이 서브뷰의 `@ObservedObject` 가 맡는다. 부모가 들고 있기만 하면 숫자가 멈춘 채로 보인다.
struct DemoStage: View {
    /// 링 위에 비워 두는 배너 자리.
    /// ⚠️ 배너 높이(46쯤)에 링과의 틈을 더한 값이다. 링의 선과 12시의 종은 틀 밖으로 조금 나오므로,
    ///    딱 맞추면 배너가 링에 얹혀 답답해 보인다.
    static let bannerSpace: CGFloat = 80

    @ObservedObject var demo: OnboardingDemoTimer
    var size: CGFloat = 230
    var fill: CGFloat = 1
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            OnboardingDemoRing(totalSeconds: demo.totalSeconds, alerts: demo.alerts,
                               elapsed: demo.elapsed, size: size, fill: fill)
                .padding(.top, Self.bannerSpace)
            if let label = demo.ringingLabel {
                HStack(spacing: DSSpacing.md) {
                    Image(systemName: "bell.fill")
                    Text(label).font(.body.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, DSSpacing.xxl)
                .padding(.vertical, DSSpacing.md)
                .background(Capsule().fill(DSColor.marker))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: demo.ringingLabel)
        .onChange(of: demo.isFinished) { _, finished in
            if finished { onFinished() }
        }
        .onDisappear { demo.stop() }
    }
}
