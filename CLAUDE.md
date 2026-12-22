# Rereminder - Claude 개발 워크플로우 문서

## 프로젝트 개요
Rereminder(두번알림)는 iOS, watchOS, 위젯을 지원하는 스마트 타이머 애플리케이션입니다.
사용자가 원하는 시점마다 알림을 받을 수 있으며, 운동, 발표, 스터디 등 시간 관리가 필요한 순간에 활용됩니다.

## 프로젝트 구조

```
Rereminder/
├── Rereminder/                      # 메인 iOS 앱
│   ├── Views/                 # UI 컴포넌트
│   │   ├── Components/        # 재사용 가능한 UI 컴포넌트
│   │   └── *.swift           # 화면별 뷰
│   ├── ViewModels/           # 뷰모델 (MVVM 패턴)
│   ├── Assets.xcassets/      # 앱 리소스
│   └── RereminderApp.swift         # 앱 진입점
│
├── RereminderWatch/      # Apple Watch 앱
│   ├── Views/                # Watch 전용 UI
│   ├── ViewModels/           # Watch 뷰모델
│   └── RereminderWatchApp.swift    # Watch 앱 진입점
│
├── RereminderWatchWidget/    # 워치 스마트 스택 위젯 (워치 앱에 임베드)
│   ├── RereminderWatchWidgetBundle.swift   # 위젯 묶음 진입점
│   └── RereminderWatchTimerWidget.swift    # 타이머 카드 (4가지 accessory 가족)
│
├── RereminderAlarm/                # 위젯 & Live Activity
│   ├── RereminderAlarm.swift       # 위젯 구현
│   └── RereminderAlarmLiveActivity.swift  # Live Activity 구현
│
├── RereminderClip/           # App Clip (경량 체험판)
│   ├── RereminderClipApp.swift   # 클립 진입점
│   ├── ClipTimerView.swift       # 단일 화면 UI
│   ├── ClipTimerViewModel.swift  # TimerEngine 래핑
│   ├── ClipAlertPlanner.swift    # 알림 3개 자동 배분 로직
│   └── Assets.xcassets/
│
└── Shared/                   # 공유 모듈 (iOS, Watch, Widget)
    ├── Models/               # 데이터 모델
    │   ├── Timer.swift       # 타이머 모델
    │   ├── TimerRecord.swift # 타이머 기록
    │   ├── RereminderTimerData.swift
    │   ├── TimerActivityAttributes.swift
    │   └── AlarmAttributes.swift
    ├── Modules/              # 비즈니스 로직
    │   ├── TimerEngine.swift # 타이머 엔진
    │   ├── RereminderAlarmManager.swift
    │   ├── AppStateManager.swift
    │   ├── WatchConnectivityManager.swift
    │   └── ToastManager.swift
    └── Intents/              # App Intents (Siri, Shortcuts)
        └── TimerIntents.swift
```

## 개발 워크플로우

### 1. 브랜치 전략
- **main**: 프로덕션 릴리즈 브랜치
- **dev**: 개발 통합 브랜치 (기본 작업 브랜치)
- **feature/이슈번호**: 새 기능 개발
- **fix/이슈번호**: 버그 수정
- **refactor/설명**: 리팩토링 작업

**현재 브랜치**: `dev`

### 2. 개발 시작 전
```bash
# dev 브랜치 최신화
git checkout dev
git pull origin dev

# 새 기능 브랜치 생성
git checkout -b feature/이슈번호
```

### 3. 개발 중
- Xcode에서 개발 진행
- 빌드 및 테스트 확인
- 변경사항 커밋 (Commit 가이드 참고)

### 4. PR 생성
- dev 브랜치로 PR 생성
- PR 템플릿 참고하여 설명 작성

## 버전 관리

### 중앙 집중식 버전 관리
모든 타겟(iOS, Watch, Widget)의 버전을 한 곳에서 관리합니다.

**설정 파일**: `Config/Version.xcconfig` (프로젝트 레벨 baseConfiguration — 타겟 하드코딩 금지)

### 버전 업데이트 방법

```bash
# 현재 버전 확인
./scripts/update_version.sh --show

# 새 버전 릴리즈 (예: 1.0.7)
./scripts/update_version.sh 1.0.7

# 빌드 번호만 증가 (TestFlight 업로드 전)
./scripts/update_version.sh --build-only
```

### 버전 규칙
- **MARKETING_VERSION**: 사용자에게 보이는 버전 (예: 1.0.7)
  - X.Y.Z 형식
  - Major.Minor.Patch
- **CURRENT_PROJECT_VERSION**: 빌드 번호 (정수)
  - TestFlight 업로드마다 증가

### 동작 방식 (설정 완료 — 추가 작업 없음)
`Config/Version.xcconfig` 가 프로젝트 레벨 base configuration 이고,
**어떤 타겟도 버전을 자기 빌드 설정에 갖고 있지 않습니다.** 파일 하나 = 전 타겟.

**절대 하지 말 것** (2026-07-27 에 정리한 문제들):
- 타겟 Build Settings 에 `MARKETING_VERSION` 을 넣기 → xcconfig 를 덮어써서 중앙 관리가 무력화됨
- 저장소 루트에 `Version.xcconfig` 를 만들기 → 예전에 루트/`Config/` 두 파일이 공존했고,
  프로젝트는 루트를, 스크립트·문서는 `Config/` 를 봐서 값이 계속 어긋났음

검증: `./scripts/update_version.sh --show` 와 각 타겟의 `-showBuildSettings` 값이 일치해야 함

## 커밋 컨벤션

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

### Type 종류
- **feat**: 새로운 기능 추가
- **fix**: 버그 수정
- **docs**: 문서만 수정
- **style**: 코드 포맷팅 (기능 변화 없음)
- **refactor**: 코드 구조 개선 (기능 변화 없음)
- **test**: 테스트 코드 추가/수정
- **chore**: 빌드, 설정 등 유지보수

### 커밋 예시
```
feat: 타이머 일시정지 기능 추가

사용자가 진행 중인 타이머를 일시정지하고 재개할 수 있는 기능을 구현했습니다.
- TimerEngine에 pause/resume 메서드 추가
- TimerRunningView에 일시정지 버튼 UI 추가
- Watch 앱 동기화 처리
```

## 코딩 스타일 가이드

### Swift 스타일
- [Apple Developer Academy Swift Style Guide](https://github.com/DeveloperAcademy-POSTECH/swift-style-guide) 준수
- MVVM 아키텍처 패턴 사용
- SwiftUI 기반 UI 구현

### 네이밍 컨벤션
- **View**: `*View.swift` (예: TimerRunningView.swift)
- **ViewModel**: `*ViewModel.swift` (예: TimerViewModel.swift)
- **Model**: 명사형 (예: Timer.swift, TimerRecord.swift)
- **Manager**: `*Manager.swift` (예: AppStateManager.swift)

### 파일 구조
```swift
// 1. Import 문
import SwiftUI
import Combine

// 2. 타입 정의 (struct, class, enum)
struct TimerView: View {
    // 3. Properties
    @StateObject private var viewModel: TimerViewModel

    // 4. Body
    var body: some View {
        // UI 구현
    }

    // 5. Private methods
    private func setupTimer() {
        // 구현
    }
}

// 6. Extensions (필요시)
extension TimerView {
    // 추가 기능
}
```

## 주요 컴포넌트 설명

### Core Components
- **TimerSections** (`Shared/Modules/TimerSections.swift`): 알림 경계로 구간을 나누는 단일 소스.
  링·구간 리스트·발표 시작이 전부 이 계산을 쓴다 (따로 계산하면 보이는 구간과 울리는 구간이 갈라진다)
- **TimeMapper** (`Shared/Modules/AngleCalculator.swift`): 시간↔각도(원의 한 바퀴 길이 포함 — 아래 "원의 한 바퀴 길이") + 시간 표기(`mmss`,
  한 시간 넘으면 `clockText`)·입력 범위
  (`maxMinutes`/`clampedInput`). 다이얼 범위를 아는 유일한 곳 — 피커가 따로 60분을 적어 뒀다가
  110분을 못 줄이던 버그가 났다
- **TimerEngine** (`Shared/Modules/TimerEngine.swift`): 타이머 로직의 핵심 엔진
- **AppStateManager** (`Shared/Modules/AppStateManager.swift`): 앱 상태 관리
- **WatchConnectivityManager** (`Shared/Modules/WatchConnectivityManager.swift`): iOS-Watch 통신
- **EscalatingAlert** (`Shared/Modules/EscalatingAlert.swift`): "확인할 때까지 알린다" —
  종료 알림 되풀이 + 다른 기기로 번지기 (아래 절 참고)
- **RoundedRectRing** (`Shared/DesignSystem/RoundedRectRing.swift`): 화면 테두리를 따라가는
  둥근 사각 링의 경로·좌표(순수 함수). **워치 실행 화면**이 쓴다
- **WatchTimerState** (`Shared/Modules/WatchTimerState.swift`): 워치 앱 ↔ 워치 스마트 스택 위젯이
  함께 보는 타이머 상태 한 벌. 두 프로세스가 같은 숫자를 말하게 하는 유일한 장치
  (아래 "워치 스마트 스택" 참고)
- **RereminderAlarmManager** (`Shared/Modules/RereminderAlarmManager.swift`): 알림 관리
- **ReviewRequestManager** (`Shared/Modules/ReviewRequestManager.swift`): 앱스토어 리뷰 요청 관리

### 반복을 앱이 먼저 알아챈다 (RepeatDetector)
이 앱은 **상황이 반복되는 사람**에게만 팔린다(매주 수업, 매일 운동, 매번 같은 발표 형식).
그런데 그 반복을 앱에 남기려면 사용자가 스스로 "저장"을 결심해야 했고, 결심은 잘 나지 않는다.
반복은 이미 증거로 남아 있으므로 그 결심을 앱이 대신한다 — `RepeatDetector`.

판정은 두 갈래다 — **①저장 제안**("이 설정을 기억해 둘까")과 **②시간대 제안**("지금 이걸
하려던 참 아닌가"). 답이 다르므로 상한·기록도 따로 센다.

- 타이머를 시작할 때마다 **설정 지문(시간 + 알림 지점) + 그날 날짜 + 요일·시각**을 남긴다
  (`TimerViewModel.start`). 문구·이름은 지문에 넣지 않는다 — 같은 상황이면 같은 설정이다.
- **서로 다른 날 2일 이상**이면 반복으로 본다. ⚠️ **같은 날 다섯 번은 한 번의 상황이다** —
  실행 횟수로 세면 포모도로처럼 하루에 여러 번 도는 사용이 첫날부터 걸린다.
- 제안은 앱을 열었을 때 **마지막 설정을 복원한 뒤에** 판단한다(`offerToSaveRecurringSetupIfDue`).
  그 순간 다이얼에 올라온 설정이 곧 "또 하려는 그것"이다.
- ⚠️ **잔소리가 되지 않는 것이 이 기능의 성패다.** 세 겹으로 막는다:
  한 설정에 **한 번만**(거절해도 저장해도 `markProposed`), 전체 **3회** 상한,
  그리고 다른 안내(기기 질문·피드백 넛지·그랜드파더링)가 뜨는 차례면 **양보**한다.
- 이미 같은 시간·알림의 템플릿이 있으면 ①의 후보가 아니다(앱이 이미 기억하고 있다).
- **무료 사용자에게도 ①을 한 번 띄운다**(`maxFreeProposals` = 1, `markProposed(asFree:)`).
  문구가 처음부터 "Pro 로 기억해 두기"라고 말하고, 누르면 다이얼에 올린 뒤 페이월을 연다.
  ⚠️ 무료는 콜드 런치에 다이얼이 기본값이라 **마지막으로 쓴 설정**(`lastUsedSetup`)으로 판단한다 —
  다이얼로 보면 무료에서는 반복이 영영 잡히지 않는다. 자세한 건 아래 "앱이 기억한다" 절.
- **②시간대 제안**(`timeOfDaySuggestion`): 같은 **요일**·비슷한 **시각**(±1시간)에 서로 다른 날
  2일 이상 되풀이했으면, 그 시간에 앱을 열었을 때 "늘 이맘때 하시던 거네요"라고 묻고
  수락하면 다이얼에 올려 준다(`applyRepeatConfig` — 시작하지는 않는다).
  상한은 **2회**로 ①보다 적다 — 틀렸을 때 더 성가시다.
  ⚠️ **①과 ②를 한 번에 띄우지 말 것** — 앱을 열자마자 두 번 물으면 둘 다 안 읽힌다.
  ②를 먼저 보고, 띄웠으면 ①은 그 차례를 건너뛴다.
- ⚠️ 문구는 덮지 않는다 — 지문에 문구가 없으므로, 덮으면 사용자가 써 둔 말을 근거 없이 지운다.

⚠️ **날짜는 `LocalDay.stamp` 로 센다** — `timeIntervalSince1970 / 86400` 으로 세면 UTC 자정이
경계라 **한국에서는 오전 9시에 하루가 바뀐다.** 아침 8시와 10시에 한 번씩 쓴 것이 "이틀 반복"이
되어 첫날부터 제안이 뜬다(`RepeatDetectorTests` 가 이걸 잡았다). `PrealertGrace` 의 "하루 한 번"도
같은 함수를 쓴다.

### 다음 자리 예약 — 석 달 뒤에 기억해 주길 기대하지 않는다
`Rereminder/Modules/NextOccasionReminder.swift` + `Views/NextOccasionSheet.swift`.

돈을 낼 사람 중 하나(학회 발표자·분기 워크숍 진행자)는 **아픔은 강한데 주기가 길다.** 발표에서
잘린 그날 저녁에 앱을 깔고, 전날 리허설에서 잘 쓰고, 석 달 동안 열지 않는다. 그 사이 앱은 알림
한 번 보내지 않고 잊히며, 다음 발표가 잡히면 그는 **같은 검색을 다시 해서 다른 앱을 깐다.**

- ⚠️ **`RepeatDetector` 로는 이 사람을 못 잡는다** — 그쪽은 **주 단위 반복**(같은 요일·시각)을
  보는 장치라 분기 주기에는 영영 걸리지 않는다. 그래서 별도 경로다. 둘을 합치지 말 것.
- 세션을 **끝까지 마친 직후** 날짜 하나만 묻고(`NextOccasionSheet`), 그 **전날 저녁 19시**에
  로컬 알림을 건다. 발표 전날 저녁이 리허설 시간대다 — 당일 아침에 알려 봐야 고칠 게 없다.
  그래서 **고를 수 있는 날짜는 모레부터**다(내일 자리는 전날 저녁이 이미 지났다).
- 시트에서 **날짜 말고는 아무것도 묻지 않는다.** 세션을 막 끝낸 사람은 뒷정리 중이고, 그 자리에서
  폼을 채우게 하면 그냥 닫는다. 설정은 방금 쓴 것을 그대로 싣는다.
- ⚠️ **잔소리가 되면 실패하는 기능이다.** 네 겹으로 막는다(`NextOccasionReminderTests` 11개):
  ① 세션 모드로 완주했을 때만 ② 주 단위 반복 사용자에게는 묻지 않음
  ③ 아직 지나지 않은 예약이 있으면 묻지 않음 / 거절하면 완주 5회 유예 ④ 전체 3회 상한.
  다른 안내(피드백 넛지·기기 질문·반복 감지·창단 후원자)가 뜨는 차례면 양보한다.
- ⚠️ 지난 예약은 앱을 열 때 `clearIfPassed` 로 치운다 — 남겨 두면 "예약이 있다"고 판단해
  **발표 한 번 하고 영영 다시 묻지 않는다.**
- 판정 기준: `next_occasion_booked` 이벤트를 남긴 설치가 실제로 그날 돌아오는가.
- **전날 저녁부터 그날까지 앱을 열면 그 설정을 다이얼에 올린다**(`RememberPitch.eveBookingToPrepare`,
  Pro·무료 모두 — 시트가 그렇게 약속했다). 알림을 탭하지 않고 직접 열어도 같다.
  한 예약에 한 번만 올린다(그 뒤에 바꾼 설정을 덮으면 안 된다). 무료 사용자에게는
  "이게 Pro 가 매번 하는 일"이라는 알림창이 붙는다.

### "앱이 기억한다"를 무료 사용자에게 보여 주는 세 자리 (RememberPitch)
`Rereminder/Modules/RememberPitch.swift`(판정) + `Views/Components/RememberRecallLine.swift`.

Pro 가 파는 한 문장이 "앱이 설정을 기억한다"인데 무료 사용자는 그 가치를 **겪을 길이 없었다** —
콜드 런치에 다이얼이 조용히 기본값으로 돌아가니 "원래 그런 앱"으로 읽혔다.
그래서 **방금 겪은 불편에 이름을 붙이는** 자리를 셋 둔다(2026-09-16):

- **① 다시 연 순간의 한 줄**: 다이얼이 기본값이고 마지막 설정이 기본값과 다르면 원 아래(템플릿 바
  위)에 "지난번엔 25:00, 알림 3개였어요. Pro 는 이걸 기억해 둡니다." **모달이 아니다.**
  하루 한 번, 통틀어 7일(`maxRecallDays`). 다이얼을 바꾸거나 결제하면 물러난다.
  ⚠️ 눌러도 설정을 올려 주지 **않는다** — 올려 주면 Pro 가 파는 일을 공짜로 하게 된다.
- **② 반복 감지**: 위 `RepeatDetector` 절. 무료에게 한 번.
- **③ 다음 자리 전날**: 위 "다음 자리 예약" 절. 체험은 이날 한 번이다.
- **④ 손으로 다시 맞춘 순간**: 콜드 런치에 기본값으로 돌아간 다이얼을 사용자가 **직접** 지난번 설정에
  맞추고 1초 머물면 같은 자리에 "다시 손으로 맞추셨네요. Pro 는 이걸 다이얼에 기억해 둡니다."
  앱이 대신 올려 준 경우(시간대 제안·전날·반복 제안)는 세지 않는다(`reentryTarget = nil`).
- ⚠️ **Pro 언급은 설치당 예산 하나로 센다 — `ProMention`.** 자리마다 따로 세면 하나씩은 절제돼 보여도
  합쳐서 한 사람이 열 번 넘게 듣는다. 넛지는 처음 몇 번이 일을 하고, 알아들은 뒤에는 잔소리다.
  통틀어 **3번**, 자리마다 **한 번**, 한 번 말하면 **3일** 쉰다, 권유를 **한 번 눌렀거나 페이월을 2번
  봤으면 멈춘다.** 전날에 설정을 올려 주는 **약속**은 예산과 무관하고 말만 빠진다.
  사용자가 잠긴 기능을 눌러 여는 페이월은 대답이지 넛지가 아니라 예산을 쓰지 않는다.
  **새로 Pro 를 먼저 꺼내는 자리를 만들면 반드시 이 예산을 거칠 것.** 테스트: `ProMentionTests` (11개)
- **문구 실험**(`ProMention.CopyVariant`): 세션 모드를 써 본 사람만 반씩 나눠 한쪽엔 "앱이 기억한다",
  다른 쪽엔 "구간 이름·대본까지 저장"을 앞세운다. 갈래는 **처음 권유를 그릴 때 정해져 바뀌지 않는다.**
  바꾸는 건 문구뿐 — 페이월·예산·빈도는 같아야 비교가 된다. 판정은 스냅샷
  `flag.pitchCopySession`/`flag.pitchCopyRemember` × `flag.isPaid`(뷰어 "권유" 섹션).
  ⚠️ Pro 는 구간 이름·대본을 **템플릿으로 저장**할 뿐 다시 열 때 복원하지 않는다 — 문구에 "돌아온다"고 쓰지 말 것.
- ⚠️ **한 번에 하나만.** 순서는 ③ → 시간대 제안 → ② → ① (`TimerUnifiedView.setupOnAppear`).
  ③이 다이얼을 채웠으면 나머지는 전부 건너뛴다.
- 원격 플래그 `RereminderFlag.rememberPitchEnabled` 로 끌 수 있다(CloudKit `RemoteFlags` 필드,
  없으면 켬). 꺼도 ③의 **설정 올려 주기**는 약속이라 계속하고 권유 문구만 빠진다.
- 지표: `remember_pitch_shown:{recall|repeat|eve}` → `remember_pitch_tapped:{…}` →
  `paywall_converted:unlimitedTemplates`. 세 자리 중 어디가 통하는지를 가른다.
- 테스트: `RereminderTests/RememberPitchTests.swift` (11개)

### 무료 기간 — 먼저 충분히 써 보고, 그 뒤에 처음으로 묻는다 (FreeUse, 2.3.5)
`Shared/Modules/FreeUse.swift` + `ProGate` + `Views/FreeUseReachedView.swift`. **아래 절들에 적힌 "저장·불러오기는 Pro", "무료는 콜드 런치에 기본값",
"템플릿 무료 몫 없음", "`RememberPitch` 권유", `LegacyFreeNotice` 안내는 이 절이 대체한다**(판단의 역사로 남겨 둔다).

- 문턱에 닿을 때까지(완주한 **서로 다른 날** 14일 또는 세션 완주 5회) 모든 기능이 열리고, 앱이 먼저 Pro 를 꺼내지 않는다(`ProMention`).
- ⚠️ **이미 누리던 것은 줄이지 않는다.** 판정은 언제나 예전보다 넓어야 한다. 무료 기간에는 5+5 를 태우지 않아 문턱 뒤에도 원래 남은 횟수가 그대로다.
  결제자·평생 무료·창단 후원자·선물 받은 사람은 무료 기간과 무관하게 그대로다. `FreeUseTests` 가 지킨다.
- 문턱 뒤 무료: 언제나 무료 = 마지막 설정 복원·저장한 템플릿 불러오기·오버타임. 새 저장은 3개까지(시드 제외, 넘게 있어도 지우지 않는다).
  기록은 문턱 전 기록 + 최근 30일. 세션 모드는 남은 5+5.
- ⚠️ `isProUser` 에 무료 기간을 섞지 말 것 — 창단 후원자 판정과 `flag.isPaid` 가 틀어진다. 판정은 `ProGate.canRememberSetup`·`evaluate` 에서 한다.
- ⚠️ 시작할 때 저절로 저장(`automatic`)은 무료 몫을 쓰지 않는다(`AutoSavedSetups` 가 그 id 를 기기에 적는다 — 모델 필드가 아니라 CloudKit 스키마가 그대로다).
  돈을 내지 않은 사람이 **직접 저장한** 템플릿은 어떤 경우에도 지우지 않는다.
- **무료 기간에 저절로 저장된 것은 문턱 뒤에 지운다고 알리고 지운다 — 남겨 달라고 하면 남긴다**(2026-12-02 결정, `AutoSavedCleanupView`).
  ⚠️ 말없이 지우지 말 것. 목록을 보여 주고 고르게 한다(기록이 생기기 전 것은 날짜로 어림해 직접 저장한 것이 섞일 수 있다).
  지울 때 실행 기록은 떼어 남긴다(`deleteKeepingHistory`, 관계가 cascade 다). 남긴 것도 무료 몫을 쓰지 않는다.
  쓸어내려 닫으면 아무것도 하지 않고 다음 실행에 다시 묻는다. 지표: `auto_saved_cleanup:{removed|kept}`. 테스트: `AutoSavedSetupsTests`
- 칸: 기억 = 템플릿 무제한 + 전체 기록, Pro = 기억 + 세션 모드·대본(`Feature.tier`).
- `RememberPitch` 의 다시 연 순간·손으로 다시 맞춘 순간은 복원이 무료가 되어 조건이 서지 않는다. 전날 권유 알림창은 지웠고 토스트만 남았다.
- ⚠️ LeeoKit 이 만든 선물 코드로 Pro 를 여는 길은 뺐다(지침 3.1.1, 클립키보드 5.1.16 거절) — 되살리지 말 것. 이미 받은 Pro 는 `hasLegacyGiftPro` 로 남는다.
- 선물은 **App Store 오퍼 코드**로 다시 판다(LeeoKit 3.40, 클립키보드와 같다): `RereminderSpec.giftConfig`(Pro, `gift.pro`) · `moreGiftConfigs`(기억, `gift.plus`, 묶음 열쇠 `com.xa.toki#com.xa.toki.remember`).
  보내는 사람이 소모성 선물 상품을 사면 FeedbackHub 의 오퍼 코드 묶음에서 한 장을 링크로 보내고, 여는 것은 App Store 다.
  ⚠️ 묶음이 비면 산 사람이 "준비 중" 에서 기다린다 — 배포 전에 FeedbackHub 에서 등급별 묶음을 채울 것. 선물 상품은 `productIDs`·`entitlementIDs` 에 넣지 않는다.
- 설정 ▸ 요금제와 응원(`Plan & Support`) 칸: 요금제 줄 → 응원(후원 단계 배지) → 선물하기(`SettingsGiftView`) → 구매 복원. 문구는 `GiftAndTipSection.swift`.
- 지표: 스냅샷 `freeUse.days`·`freeUse.sessions`·`flag.freeUseActive`, 이벤트 `remember_pitch_shown:freeUse`. 테스트: `FreeUseTests`

### 결제 게이트 — 파는 축은 "세션 운영"이다
⚠️ **예비 알림은 무제한 무료다.** `ProGate.freePrealertLimit`(무료 2개)·`PrealertGrace`(하루 한 번
유예)·`Feature.unlimitedPrealerts` 는 **삭제됐다 — 되살리지 말 것.**

왜: 이 앱이 기본 시계 앱 대신 설치될 이유는 "끝나기 전에 여러 번 알려 준다" 하나뿐인데, 바로
그것을 개수로 세면 무료 사용자가 손에 쥔 것은 **기능적으로 기본 타이머**다. 결제는 잔존 위에서만
일어나는데 잔존이 생길 자리를 게이트가 먼저 막았다. 게다가 그 벽에 걸리는 사람은
**발표자·강사·퍼실리테이터**(= 실제로 돈을 낼 사람)이고, 25/5로 고정된 포모도로 사용자는 알림
2개로 충분해 페이월을 한 번도 보지 않았다 — **정확히 반대로 걸려 있었다.**

- **Pro 가 파는 한 문장은 "앱이 당신의 설정을 기억한다"**이다. 템플릿 저장·불러오기 +
  마지막 설정 복원이 그 알맹이고, 세션 모드(구간 이름·대본)·오버타임·기록도 같은 Pro 안에 있다.
  게이트는 흩어지지 않고 `ProGate.canRememberSetup` 하나로 통일된다.
- ⚠️ **템플릿에 무료 몫이 없다.** 예전의 `freeTemplateLimit = 3` 은 삭제됐다 — **개수로 다시
  나누지 말 것.** 예외는 날짜 하나뿐이다 — **개편 전에 만든 템플릿은 무료에서도 불러온다**
  (`LegacyFreeNotice.isPreChangeTemplate`, 2.2.8). 그 사람들이 무료로 쓰던 것이고, 새로 저장하는 건 여전히 Pro 다. 저장·불러오기 자체가 파는 물건이다. 체험(5+5)도 없다: 기억은 쌓여야 값이
  나오는데 체험이 끝나면 쌓인 것이 사라져 "몇 번 더 써 보세요"가 성립하지 않는다.
- ⚠️ **무료 사용자는 앱을 껐다 켜면 다이얼이 기본값으로 돌아온다**
  (`restoreLastUsedConfigIfNeeded` 가 `canRememberSetup` 을 본다). 단 **콜드 런치에만** —
  홈에 다녀오는 정도로 초기화되면 그건 제한이 아니라 **고장**으로 읽힌다
  (`onAppear` + `didRestoreLastUsedConfig` 가 그 경계를 만든다).
- ⚠️ **저장(`persistLastUsedConfig`)은 무료에서도 계속 한다.** 결제하는 순간 마지막에 쓰던
  설정이 그대로 돌아오는 편이, 결제하고 빈손으로 시작하는 것보다 낫다.
- ⚠️ **못 하는 일을 권하지 않는다 — 권할 때는 처음부터 Pro 라고 말한다.** 온보딩의 "템플릿 저장"
  버튼은 내지 않는다(대신 그런 것이 있다는 한 줄만). 반복 저장 제안은 무료에게 **한 번**, 문구가
  "Pro 로 기억해 두기"인 형태로만 뜬다 — 저장 버튼을 보여 놓고 누르는 순간 막는 일은 여전히 없다
  (위 "앱이 기억한다" 절).
  이미 저장해 둔 템플릿은 **사라지지 않고 잠긴 채로 보인다** — 소리 없이 없어지면 "잃어버렸다"가
  되고 그건 결제가 아니라 분노다.
- 지표 임계값은 게이트를 따라가지 않는다: `UsageInsights.templateUserThreshold`(1, 고정).
- ⚠️ **사람에게 보이는 이름은 "세션 모드"다("발표 모드" 아님).** 필라테스·요가 강사는
  "발표 모드"를 보고 자기 것이라고 생각하지 않는데 실제로는 그가 이 기능의 주 사용자다
  ("세션"은 강사·트레이너가 쓰는 말이고 학회 발표자에게도 통한다).
  ⚠️ 반면 **코드 식별자는 `presentationMode` 그대로 둔다** — `Feature.rawValue` 가 분석 이벤트
  슬라이스(`paywall_shown:presentationMode`)와 스냅샷 키에 그대로 실려 있어 바꾸면 예전 데이터와
  갈라진다. 파일·타입 이름(`PresentationSectionList` 등)도 같은 이유로 유지.
  ⚠️ 온보딩의 **"발표"는 상황 이름**(`OnboardingUseCase`)이라 그대로 둔다 — 모드 이름이 아니다.
- ⚠️ **워치·맥을 유료로 돌리지 말 것.** 수업 중 강사 손목에서 진동하는 워치 화면은 다른 강사에게
  보이는 **유일한 광고**다. 막으면 획득 경로를 스스로 끊는다.
- ⚠️ 지표 임계값을 게이트에 묶지 말 것. `UsageInsights.heavyAlertThreshold`(3, 고정)와
  `UsageMetrics.multiAlertThreshold`(2, 고정)는 **게이트를 따라가지 않는다** — 따라가게 만들면
  변경 전후를 같은 자로 비교할 수 없다. `legacyFreeAlertLimit`(2)은 **과거 스냅샷을 읽을 때만** 쓴다.
- 결제 퍼널(`UsageInsights.stage`)의 "유료 영역을 건드렸나"는 이제 **발표 모드·템플릿**으로 센다.
  옛 축(알림 한도에 막힘)의 흔적도 함께 보는데, 예전 스냅샷을 계속 읽어야 하기 때문이다.
- 스냅샷 키 `trial.presentation`·`flag.presentationTrialExtended` 가 새 축의 체험 상태다.
  옛 키(`trial.prealerts`)는 늘지 않지만 **이름을 재활용하지 않는다** — 재활용하면 예전 값과
  합산돼 지표가 조용히 틀어진다. `UsageMetrics` 의 `alertLimitHits`·`graceGrants` 도 같은 이유로
  **늘지 않지만 남겨 둔** 키다.

### 가격 트림 — 요구하는 금액은 방금 겪은 불편의 크기를 따라간다 (ProTier)
`Shared/Modules/StoreManager.swift`(`ProTier`·`ProductID`·`SubscriptionMark`) + `ProGate.Feature.tier` + `PaywallView`.

**2.3.5 (2026-10-27) 세 칸 사다리로 바꿨다.** 칸은 무료 · 기억(Plus) · Pro, 유료 칸마다 **연 구독과 평생**을 나란히 판다.
아래 2.3.3 표의 가격은 옛 값이다. 지금 상품(가격은 App Store Connect 가 원본, 코드에 적지 않는다):

| 상품 | 여는 칸 | 종류 |
|---|---|---|
| `com.xa.toki.remember` | 기억 평생 | 비소모성 |
| `com.xa.toki.plus.yearly` | 기억 연 구독 | 자동 갱신(그룹 하나, 낮은 단계) |
| `com.xa.toki.pro` | Pro 평생 | 비소모성 |
| `com.xa.toki.pro.yearly` | Pro 연 구독 | 자동 갱신(같은 그룹, 높은 단계) |
| `com.xa.toki.pro.upgrade` | 기억 평생에서 Pro 평생으로(차액) | 비소모성 |
| `com.xa.toki.pro.graduate` | 구독 졸업가 Pro 평생(구독 중인 사람에게만) | 비소모성 |
| `com.xa.toki.gift.pro` · `tip.*` | 그대로 | 소모성 |

- 연 구독은 처음 보는 사람에게 첫 해 반값(App Store 첫 구독 할인, 같은 상품). 화면은 LeeoKit `LeeoTermPicker` 가 그린다.
- ⚠️ **래치(Keychain `rereminder.pro.purchased`)에는 평생만 적는다**(`lifetimeProProductIDs`). 연 구독은 만료일이 있는
  표식(`SubscriptionMark`, UserDefaults)이다. 구독까지 래치에 적으면 구독이 끝나도 Pro 가 남는다.
  표식도 래치처럼 **조회가 비었다고 지우지 않는다**. 만료일이 지나면 저절로 닫히고, 환불을 `Transaction.all` 로 확인했을 때만 지운다.
- `entitlementIDs`(= `StoreManager.fullProductIDs`) = Pro 평생 · 올리기 · 졸업 · Pro 연 구독. 기억 두 상품은 넣지 않는다.
- **언제나 평생 패스**(LeeoKit `LeeoForeverPass`, 피드백 허브 iCloud): 열려 있으면 Pro. 패스 상품은 앱 상품 목록에 넣지 않는다.
  `StoreManager.foreverPass` 가 들고 있고, 앱 시작과 구매 복원에서 `refresh()`. 정적 판정용으로 `rereminder.foreverPass.active` 에 옮겨 적는다.
- **구독 졸업**(`Rereminder/Modules/SubscriptionGraduation.swift`): 구독 중이고 `LeeoGraduation.isDue`(6개월째 · 갱신 7일 전,
  창마다 한 번)면 앱 시작 3초 뒤 시트를 한 번. 시트가 실제로 보였을 때만 `markOffered`. 설정 Pro 칸에 구독 중일 때만
  '구독 관리 열기' · '평생으로 바꾸기' 줄. 평생 Pro 를 이미 가졌으면 바꾸기 줄은 빠진다.
- 페이월: 무료 · 기억 · Pro 세 칸 카드(사다리 순서 고정, 들어온 자리의 칸은 테두리). 유료 칸마다 `LeeoTermPicker` + 그 칸의 구매 버튼.
  기억 평생을 산 사람의 Pro 평생은 올리기 상품(`proLifetimeOffer`). 카드 아래 `LeeoLifetimePriceNotice`(Pro 평생이 오른다) ·
  `LeeoForeverPassLine`. 맨 아래 문구는 "평생은 한 번 결제, 연 구독은 자동 갱신" 고지다(구독 심사 필수).
- 지표: 스냅샷 `flag.subscribed`, `flag.isPaid` 는 구독도 결제로 센다. 테스트: `PricingLadderTests`.
- `RereminderSpec.monetization` 은 `.freemiumSubscription` 이다(구독을 팔면 약관 URL 이 필수).
- 사람이 할 일(상품 생성 · 가격 · 구독 그룹 · 첫 해 할인): `docs/OPERATIONS_CHECKLIST.md` 9번.
- ⚠️ **구독을 파는 앱은 `APPSTORE.md` 의 모든 언어 설명 끝에 표준 EULA 링크**
  (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`)와 개인정보처리방침 링크가 있어야 한다.
  2.3.6 이 "Terms of Use (EULA) 링크 없음"으로 메타데이터 거절됐다(2026-11-09). 설명을 다시 쓸 때 그 두 줄을 빼지 말 것.

2.3.3 의 기록(트림을 처음 나눈 이유):

예전에는 $9.99 평생 Pro 한 장뿐이라 "지난번 설정이 사라졌다"는 작은 불편에도 세션 모드까지 든
전체 패키지를 내밀었다. 그래서 **기능으로** 두 트림을 나눴다(2026-10-16):

| 트림 | 상품 | 가격 | 여는 것 |
|---|---|---|---|
| 기억 `.remember` | `com.xa.toki.remember` | $2.99 | 템플릿 저장·불러오기 + 마지막 설정 복원 |
| Pro `.session` | `com.xa.toki.pro` | $9.99 | 기억 + 세션 모드·대본·오버타임·기록 |
| (업그레이드) | `com.xa.toki.pro.upgrade` | $6.99 | 기억 구매자만 보는 차액 상품. 권한은 Pro 와 같다 |

- ⚠️ **`StoreManager.isProUser` 는 예전 그대로 Pro 전체다.** 기억은 `canRememberSetup`·`tier` 로만 본다.
  기존 구매자·그랜드파더링·창단 후원자는 전부 `.session` 이다 — 기억으로 떨어지면 신뢰 사고다.
- ⚠️ **`RereminderSpec.paywallConfig.entitlementIDs` 에 기억을 넣지 말 것.** LeeoStore 의 `hasPro` 가
  기억 구매자를 Pro 전체로 본다(`ProTierTests.test_rememberIsNotAFullEntitlement`).
- 기억 구매도 Pro 와 **같은 래치**다(Keychain `rereminder.remember.purchased`, 환불을 확인했을 때만 내린다).
- 게이트를 읽는 뷰는 `store.canRemember || ProGate.canRememberSetup` 로 읽는다(기억 자리) —
  `store.isPro` 로 읽으면 기억을 산 사람에게 자물쇠가 남는다.
- **페이월은 들어온 자리의 트림을 앞에 세운다** — 기능이 여는 트림(`Feature.tier`), 또는 부르는 쪽이
  넘긴 `focus`. 기억 자리(다시 연 순간·반복 감지·잠긴 템플릿)는 기억이, 세션 자리(세션 모드·기록·
  **전날 안내**)는 Pro 가 먼저다. 전날 안내는 기능은 기억이지만 사람은 세션 운영자라 `focus: .session`.
- 맨 위 한 줄(`PaywallReceipt`)은 기능 목록보다 먼저 **이 사람이 해 온 것**을 말한다
  (완주 3회·세션 2회 미만이면 띄우지 않는다 — 작은 숫자는 영수증이 아니라 놀림이다).
- ⚠️ 상품이 로드되지 않으면 그 길의 버튼이 눌리지 않는다(2.3.5 부터 칸은 늘 셋이다).
  상품이 없다고 **대표 상품(Pro)을 대신 사게 하지 않는다**(`purchase(_:)`).
- 지표: `purchase_completed:<상품 ID>` 가 어느 트림인지 말한다. 스냅샷 `flag.isPaid` 는 **어느 쪽이든
  돈을 냈다**, `flag.paidRemember` 는 기억만 산 설치(= Pro 로 올릴 후보).
- (2.3.3 의 "구독을 넣지 말 것"은 2.3.5 의 세 칸 개편으로 바뀌었다. 평생은 늘 함께 팔고, 창단 후원자 약속은 그대로다.)
- 사람이 할 일(상품 생성·현지화): `docs/OPERATIONS_CHECKLIST.md` 8번. 테스트: `ProTierTests` (14개)

### 내 혜택 — 산 사람에게 산 값이 보이게 (ProBenefitsView)
`Rereminder/Views/ProBenefitsView.swift`. 설정 ▸ Pro 칸의 **Pro / 기억 행**을 누르면 열린다(무료 행은 그대로).
- ① 한 줄 요약(무료 한도를 넘어 쓰는 만큼) ② **무료와 비교** — 저장한 설정(무료 `ProGate.freeSavedSetups` = 0,
  시드 제외), Pro 면 세션 모드 실행 수(무료 체험 `TrialCounter.secondStageLimit`) ③ 열린 기능과 그 쓰임새
  (마지막 설정 복원·구간 대본 수·오버타임·기록 수) ④ **기능 전체 보기** = 페이월 비교표를 그대로 연다.
- ⚠️ 한도는 게이트와 **같은 상수**를 읽는다. 목록을 여기 따로 적지 않는다 — 기억 트림의 "Pro 에서 더"도
  `ProGate.Feature` 에서 뽑는다. 업그레이드는 기존 페이월(`focus: .session`, 차액 상품)로 간다.
- 페이월은 이미 Pro 인 사람에게 파는 말을 하지 않는다(부제 "모든 Pro 기능이 열려 있어요", 약속 캡슐 숨김).
- **코드 사용**(`.offerCodeRedemption`)은 설정 ▸ Pro 칸(무료·기억)과 페이월에 있다. 시트가 닫히면 바로 권한을 다시 읽는다.
- 테스트: `ReleaseReadinessTests`

### 크래시 루프 · 새로 생긴 것
- `RereminderApp.launchGuard`(LeeoCrashLoopGuard): 두 번 연속 끝나지 못하면 **세이프 모드** — 기기 간 동기화를 쉬고
  돌던 타이머·마지막 설정을 되살리지 않는다(토스트로 알림). 첫 화면이 3초 살면 성공.
- `WhatsNewView`: 업데이트한 사람에게 한 번(처음 온 사람은 본 것으로만 표시). 혜택 변경 안내가 뜨는 차례면 양보.
  **내용을 바꾸면 `WhatsNewContent.version` 도 올릴 것.** 설정 ▸ Help ▸ What's New 에서 다시 연다.

### 평생 무료(그랜드파더링)도 래치다 — 재설치로 사라지면 안 된다
⚠️ **2.2.8 이전에는 그랜드파더링 자격이 `UserDefaults` 에만 있었다.** 앱을 지웠다 깔면 자격이
사라지고, 재판정에 쓰는 흔적(`selectedThemeID`·`pushEnabled`·`timerCompletionCount`)도 같은 곳에
있어 함께 지워져 **영영 돌아오지 않았다.** 2026-09-18 에 "평생 Pro 를 쓰고 있었는데 사라졌다"는
제보로 확인된 경로다. 결제 기록과 **같은 급으로** 다룬다:

- 자격은 **UserDefaults + Keychain 두 벌**로 남긴다(`grantGrandfather`). `isGrandfathered` 는
  둘 중 하나만 있어도 참이고, Keychain 에서 읽으면 UserDefaults 를 되살려 둔다.
- `isProUser` 는 **창단 후원자 표식**(Keychain `rereminder.founder`)도 근거로 본다 — 그 표식은
  결제했거나 평생 무료를 약속받은 사람에게만 주어지고 앱을 지워도 남는다.
- 앱을 켤 때(`StoreManager.init`)와 **구매 복원**에서 `recoverLostEntitlementIfPossible()` 이
  돈다. 설정 > Pro 아래 **"Pro를 쓰고 있었는데 사라졌나요?"** 줄에서 사용자가 직접 부를 수도 있다.
- ⚠️ **옛 흔적 검사를 다시 돌리지 말 것.** 그 흔적(테마를 골랐나·완주한 적 있나)은 신규 사용자도
  며칠이면 만든다 — Pro 도입 버전으로 막 올라온 **그 한 번**에만 뜻이 있는 신호다. 다시 돌리면
  새로 깐 사람에게 평생 무료가 나간다. 복구는 **Keychain 에 남은 기록만** 본다.
- ⚠️ Keychain 마저 지운 사람(기기 초기화·2.2.4 이전에 재설치)은 코드로 되살릴 수 없다 —
  설정의 그 줄이 피드백으로 안내하고, 사람이 프로모션 코드로 돌려준다.
- 테스트: `StorePurchaseLatchTests` 의 재설치·창단 후원자 표식·근거 없음 세 가지.

### 구매 기록은 래치다 — 조회가 비었다고 내리지 않는다
`Shared/Modules/StoreManager.swift`. **이 앱에서 가장 비싼 버그는 "돈 낸 사람에게 페이월이
다시 뜨는 것"이다** — 그건 기능 결함이 아니라 신뢰의 문제이고, 앱스토어 리뷰에 그대로 남는다.

예전에는 `syncFromStore` 가 `store.hasPro` 를 그대로 미러링해서, false 가 되면 Keychain 에도
false 를 적었다. 그런데 `Transaction.currentEntitlements` 는 **App Store 계정 로그아웃·기기
초기화 직후·StoreKit 캐시 미형성**에서도 조용히 빈 값을 낸다. 그 한 번이 재설치에도 살아남으라고
넣어 둔 평생 해제 기록을 지웠다.

- ⚠️ **올릴 때와 내릴 때가 대칭이 아니다.** 올리는 근거("권한이 보인다")는 확실하지만 내리는
  근거("권한이 안 보인다")는 확실하지 않다 — 조회가 실패해도 똑같이 안 보인다.
  그래서 기록을 내리는 근거는 **회수(환불)를 직접 확인했을 때** 하나뿐이다.
- ⚠️ 회수 확인은 **`Transaction.all`** 로 한다. `currentEntitlements` 는 회수된 트랜잭션을
  **아예 내보내지 않아서** 거기서는 "환불됐다"와 "조회가 비었다"를 구분할 수 없다.
- 판정은 순수 함수 `StoreManager.isRevoked(proTransactionRevocationDates:)` 에 있다 —
  **목록이 비어 있으면 false**(근거 없음), 살아 있는 트랜잭션이 하나라도 있으면 false
  (환불 후 재구매), 전부 회수됐을 때만 true.
- **결제 완료 이벤트(`purchase_completed`)는 트랜잭션으로 센다**(`reportNewPurchaseIfNeeded`).
  ⚠️ 2.2.9 까지는 페이월의 `purchase()` 가 true 일 때만 남겨, 자녀 구매 승인·인앱결제 프로모션 코드처럼
  **페이월 밖에서 생긴 결제는 이벤트가 없었다.** 지금은 권한이 처음 보이는 순간 7일 안의 본인 결제를
  원거래 ID 당 한 번(Keychain 기록) 남긴다. 옛 구매 복원·가족 공유는 세지 않는다.
  테스트: `PurchaseCompletedReportTests`
- ⚠️ **구매 기록(`storedPurchaseFlag`)은 실제 결제 트랜잭션이 보일 때만 적는다.** LeeoKit 의
  `hasPro` 는 그랜드파더링까지 참이라, 그걸로 적던 시절에는 평생 무료 사용자도 `flag.isPaid=1` 로
  나갔다. 이미 적힌 기록은 래치라 지우지 않고, 셀 때 `StoreManager.isPaidPurchase` 가 그랜드파더링을 뺀다.
- `isPro`(@Published)와 `isProUser`(static)는 **언제나 같은 답**을 내야 한다. 갈라지면
  페이월은 "구매하세요"라고 하는데 기능은 열려 있는(또는 그 반대의) 상태가 된다.

**⚠️ `ProGate` 는 static 이라 SwiftUI 가 다시 그리지 않는다.**
`ProGate.canRememberSetup` → `StoreManager.isProUser` 는 Keychain 을 읽는 정적 프로퍼티라,
값이 바뀌어도 뷰는 그것을 모른다. 그래서 구매·복원·**프로모션 코드 교환**이 끝나도 자물쇠가
그대로 남아 앱을 껐다 켜야만 풀렸다. 게이트를 읽는 뷰는 **반드시**
`@ObservedObject private var store = StoreManager.shared` 를 함께 들고
`store.isPro || ProGate.…` 형태로 읽는다 (`TemplateQuickBar`·`TimerTemplateView`·
`TimerHistoryView`·`OnboardingFlowView`·`NoticeSettingView`). 새로 게이트를 읽는 화면을
만들 때도 같은 규칙을 지킬 것.

**⚠️ 전경 복귀마다 권한을 다시 확인한다** (`TimerUnifiedView.handleScenePhase`).
프로모션 코드 교환·가족 공유·다른 기기 구매는 전부 앱 밖(App Store)에서 일어나고 흐름은 언제나
"앱 → App Store → 복귀"다. 2.2.3 까지 `verifyCurrentEntitlements` 는 **정의만 있고 호출부가 한
곳도 없어서**, 코드를 교환하고 돌아와도 잠긴 그대로였다. `loadProducts` 도 마찬가지라 페이월
가격이 빈 문자열로 뜰 수 있었다 (지금은 `PaywallView.task` 에서 부른다).

- 프로모션 코드 제보를 받으면 먼저 가를 것: **앱 프로모션 코드**(무료 다운로드)인가
  **인앱결제 프로모션 코드**인가. 앱은 원래 무료라 전자는 Pro 를 열지 않는다.
  그다음이 스토어프론트(발급한 한국 스토어 계정에서만 유효)와 Apple ID 불일치다.
- 테스트: `RereminderTests/StorePurchaseLatchTests.swift` (9개)

### 창단 후원자 — 먼저 산 사람에게 값이 떨어지지 않게
`Rereminder/Modules/FoundingSupporter.swift`. 파는 물건의 축이 바뀌고(알림 개수 → 세션 운영)
가격이 오를 때, **먼저 산 사람이 손해를 봤다**가 되면 그 사람들은 두 번 다시 이 앱을 편들지
않는다. 그래서 바꾸기 전에 약속을 먼저 걸어 둔다 — *앞으로 생기는 유료 기능은 전부, 값 없이.*

- ⚠️ **이 약속은 되돌릴 수 없다.** `grant` 만 있고 revoke 가 없는 이유다. **앞으로 유료 기능을
  추가할 때 게이트에서 `FoundingSupporter.isFounder` 를 반드시 함께 볼 것** — 그러지 않으면
  이 파일은 지키지 않은 약속의 기록이 된다.
- 경계는 **"이 버전을 처음 실행한 순간"**(`windowClosedAt`)이다. ⚠️ **출시 날짜 상수를 찍지
  말 것** — 출시일은 심사·재제출로 밀리는데 상수는 안 밀린다. 하루만 어긋나도 옛 가격에 산
  사람이 자격에서 빠지거나, 새 가격에 산 사람이 평생 무료를 받는다.
- ⚠️ **그래서 이 기능은 모델 변경과 반드시 같은 릴리즈에 나가야 한다.** 먼저 내보내면 그
  시점에 창이 닫혀, 그 뒤 변경 전까지 옛 가격에 산 사람이 자격을 못 받는다.
- 판정 세 갈래:
  ① **첫 실행에 이미 Pro** → 결제는 반드시 그보다 앞이다(`refreshFromCurrentState`).
    StoreKit 없이도 참이라 오프라인·콜드런치에서 자격을 놓치지 않는다.
    자동 Pro 환경(개발·샌드박스·맥)은 결제가 아니므로 제외한다.
  ② **`originalPurchaseDate` < `windowClosedAt`** (`refreshFromStoreKit`) — 재설치·기기 교체로
    복원해도 결제 시각은 그대로라 **한참 뒤에 복원해도 자격이 살아 돌아온다.**
  ③ **그랜드파더링된 기존 사용자**도 같은 대접(`Origin.grandfathered`). 이미 "평생 무료"라고
    말해 뒀고, 그 말의 범위를 나중에 좁히는 건 약속을 깨는 것이다.
- ⚠️ **새로 깐 설치(새 기기·아이패드·맥, `BlankStart.isNewInstall`)는 창을 "지금"이 아니라 `latestWindowClose`(2026-09-11)로 닫는다**
  (2026-12-02). Keychain 은 기기 사이에 넘어가지 않아, 개편 한참 뒤에 산 사람도 새 기기에서 처음 열면 창단 후원자가 됐다.
  그 설치는 "지금 Pro 다"로 판정하지 않고 결제 시각으로만 본다. 가족 공유로 받은 것(`ownershipType != .purchased`)과
  구독·평생 패스는 새로 자격을 만들지 않는다. **이미 받은 자격은 그대로 둔다**(사용자 결정, 회수는 여전히 없다).
- ⚠️ 판정을 `StoreManager`(`Shared/`)에 넣지 말 것 — 그 파일은 워치·위젯에서도 컴파일되므로
  앱 전용 코드를 참조하면 그쪽 빌드가 깨진다.
- 저장은 **Keychain + UserDefaults 두 벌**이고, 자격뿐 아니라 **창이 닫힌 시각까지** Keychain 에
  남긴다 — 시각을 안 남기면 새 가격에 산 사람이 **재설치·복원만으로 자격을 주워 간다**
  (`testReinstallDoesNotLetLatePurchaserSneakIn`). 테스트에서는 Keychain 을 주입해 갈아 끼운다
  (시뮬레이터에 남은 값이 다음 테스트로 샌다).

**보이는 곳** — 안내는 한 번, 표식은 계속:
- `FounderWelcomeView` (`Rereminder/Views/`): 혜택 변경 안내 **화면**. 알림 한 줄이 아니라
  화면인 이유는, 먼저 산 사람의 불안("내가 산 게 값이 떨어졌나")이 한 문장으로는 안 풀리기
  때문이다. 무엇이 어떻게 바뀌는지 **앞뒤로** 보여 주고 무엇도 빼앗기지 않는다고 확인시킨다.
  최초 1회 자동, 이후엔 설정 > Pro 줄의 "바뀌는 내용 보기"로 다시 연다.
  ⚠️ 그랜드파더링 안내(`showGrandfatherThanks`)보다 **우선한다** — 같은 말을 더 자세히 하므로
  둘 다 띄우면 겹친다. 다른 안내(기기 질문·피드백 넛지·반복 감지)는 이 화면에 양보한다.
- ⚠️ `FounderChange.current` 의 문구는 **실제로 그 변경이 나가는 릴리즈에 맞춰** 고칠 것.
  아직 안 바뀐 것을 바뀐다고 적으면 이 화면은 신뢰를 얻는 대신 잃는다.
  실제로 2.2.8 에서 "새로 사는 분은 가격이 오릅니다" 줄을 뺐다 — App Store Connect 의 Pro 가격은
  $9.99 한 건뿐이고 바뀐 기록이 없었다. 가격을 올리는 릴리즈에서 그때 다시 넣을 것.
- `FounderBadge` / `FounderPromiseRow` (`Views/Components/`): 설정 Pro 줄과 페이월에 남는 표식.
  안내는 한 번뿐이지만 **대접받고 있다는 사실은 계속 보여야** 한다.
- 테스트: `RereminderTests/FoundingSupporterTests.swift` (20개)

### 개편 전 무료 사용자 — 잃은 것을 숨기지 않는다 (LegacyFreeNotice)
`Rereminder/Modules/LegacyFreeNotice.swift`(판정) + `Views/LegacyFreeNoticeView.swift`(화면).

파는 축을 옮기며(2.2.2, 첫 배포 2.2.4) **그 전의 무료 사용자는 얻은 것과 잃은 것이 함께 생겼다** —
예비 알림 무제한을 얻었고, 템플릿 3개 무료 저장·불러오기와 마지막 설정 복원을 잃었다.
창단 후원자·그랜드파더링에게는 안내가 있었지만 **이 사람들에게만 아무 설명이 없었다.**
화면은 얻은 것 → Pro 로 옮긴 것 → **원래 쓰던 것은 그대로 두었다** → 왜, 순서로 사실만 적는다.
- **설명만 하고 돌려주지 않으면 "잃으셨습니다, 결제하세요"로 읽힌다.** 그래서 2.2.8 부터 개편 전에
  만든 템플릿은 무료에서도 불러온다(`isPreChangeTemplate` → `TemplateQuickBar.canLoad`).
  경계는 같은 `windowClosedAt` 이라 새로 설치한 사람의 시드는 여전히 잠긴다.

- ⚠️ 판정은 **날짜가 붙은 흔적**으로만 한다. 경계는 `FoundingSupporter.windowClosedAt`.
  ① 창이 이번 실행에 닫혔는데 이미 타이머를 건 적이 있다 ② 옛 알림 한도 시절에만 쌓이던 키
  (`legacyOnlyKeys`) ③ 경계보다 먼저 만든 템플릿(시드 포함) ④ 경계보다 먼저 남은 기록.
- ⚠️ **창 닫기·판정은 `seedTemplatesIfNeeded` 보다 앞이어야 한다**(`TimerUnifiedView.setupOnAppear`).
  시드가 먼저 심기면 신규 설치자의 시드가 ③에 걸려 **새 사용자 전원이 "잃었다"는 말을 듣는다.**
- 흔적은 과거의 것이라 **한 번만 본다**(`checkedKey`). 참이면 기억해 두고 설정 > Pro 줄 아래
  "달라진 점"으로 다시 연다. Pro·창단 후원자에게는 띄우지 않는다.
- 혜택 변경 안내(이것·`FounderWelcomeView`)가 떠 있으면 **다른 안내는 전부 양보한다**
  (`isShowingPlanChangeNotice`). ⚠️ 의견 요청 알림창이 먼저 뜨면 시트가 가려 **뜨지 않는다** —
  시뮬레이터에서 실제로 그랬다. 그래서 `FeedbackNudge` 판정은 이 안내 **뒤에** 있다.
- ⚠️ "지워지지 않았다·결제하면 그대로 돌아온다"는 두 가지가 지켜질 때만 참이다 — 무료에서도
  `persistLastUsedConfig` 가 저장하고, 잠긴 템플릿을 지우지 않는 것. 바꾸면 문구도 고칠 것.
- 지표: `remember_pitch_shown:legacy` → `remember_pitch_tapped:legacy`(보조 버튼 = 페이월).
- 테스트: `RereminderTests/LegacyFreeNoticeTests.swift` (10개)

### 저장소 (SwiftData) — ⚠️ CloudKit 자동 동기화를 켜지 말 것
템플릿(`Timer`)·기록(`TimerRecord`)은 앱 그룹 안의 로컬 SwiftData 스토어에 저장된다.
컨테이너는 `RereminderApp.sharedModelContainer` **하나**이고, `cloudKitDatabase: .none` 이다.
⚠️ **2.3.7 에서 바뀌었다**(`1e9d5fa`): 모델이 CloudKit 규칙을 지키게 고친 뒤 `.private(iCloud.com.xa.toki)` 로 열고, 안 되면 `.none` 으로 연다. 아래는 그 전의 기록이다.
⚠️ **2026-12-08 부터 파일은 앱 그룹이 아니라 앱 폴더(Application Support)에 있다**(`StoreLocation`). 앱 그룹의 잠긴 SQLite 가 `0xdead10cc` 크래시를 냈다(2.3.12). 처음 켤 때 한 번 복사하고 옛 파일은 남긴다. 다른 프로세스(위젯·워치)는 이 파일을 열지 않는다 — 열게 만들지 말 것. 테스트: `StoreLocationTests`

- ⚠️ **`.modelContainer(for:)` 를 쓰지 말 것.** 기본값이 `cloudKitDatabase: .automatic` 이라,
  앱에 iCloud(CloudKit) 엔타이틀먼트가 있으면 로컬 스토어에도 CloudKit 스키마 규칙을 강요한다:
  모든 속성이 optional 이거나 기본값이 있어야 하고, 관계도 optional 이어야 하며,
  `@Attribute(.unique)` 는 쓸 수 없다. `Timer`·`TimerRecord` 는 셋 다 어긴다
  (`id` 가 unique, `runs` 가 non-optional, 기본값 없는 속성 여럿).
- 그래서 피드백 허브용 iCloud 엔타이틀먼트가 붙은 뒤로 **스토어가 통째로 로드에 실패했고,
  템플릿·기록이 하나도 저장되지 않았다.** 화면에는 아무 오류도 뜨지 않고 콘솔에만
  `CoreData: error: Store failed to load` 가 찍힌다 — "템플릿이 저장되지 않는다"는 제보의 정체.
- 기기 간 타이머 동기화는 CloudKit 이 아니라 `CloudTimerSyncManager`(iCloud KVS)가 한다.
  템플릿까지 동기화하고 싶어지면 엔타이틀먼트가 아니라 **모델을 먼저** 위 규칙에 맞춰야 한다
  (unique 제거 + 마이그레이션).
- 검증: `RereminderTests/TemplateSaveTests.test_appModelContainer_loadsRealStoreAndPersists`
  (메모리 폴백으로 떨어지지 않았는지까지 본다 — 폴백은 저장이 되는 것처럼 보인다).

### 템플릿 저장 (`TimerConfigService`)
저장은 Pro 다(`ProGate.canSaveTemplate`). 그 판정은 **`saveIfNeeded` 첫 줄에서 한 번만** 한다.

- ⚠️ **"무료 = 한도 0" 으로 구현하지 말 것.** 저장한 뒤 한도 초과분을 지우는 정리 루프가
  **시드 템플릿까지 통째로** 지웠다. 무료 사용자는 타이머를 한 번 시작하는 것만으로
  (시작이 `applyCurrentSettings` → `saveIfNeeded` 를 부른다) 칩이 전부 사라졌다.
  저장을 막는 것과 갖고 있던 것을 지우는 것은 전혀 다른 일이다 — 칩은 잠긴 채로 남아야 한다
  (`TemplateQuickBar` 머리말).
- 중복은 **전체 템플릿**과 견주고, 견주기 전에 알림 오프셋을 저장될 모양(`validateInPlace` —
  범위 밖 제거 + 오름차순)으로 정규화한다. 맨 앞 하나만 보면 A·B 를 번갈아 쓸 때마다,
  정렬을 안 맞추면 순서만 다른 같은 설정이 매번 새 칩으로 쌓인다.
- `saveIfNeeded` 는 저장 결과를 돌려주고, "저장됨" 토스트는 **참일 때만** 뜬다.

### 사용 통계·피드백 (서비스 판단 루프)
"이 앱이 실제로 쓸모가 있나"를 개발자가 앱 안에서 확인하는 경로. 설계·운영 문서는
`docs/USAGE_STATS_HUB.md`(수집·집계)와 `docs/FEEDBACK_CLOUDKIT.md`(피드백).
- **UsageMetrics** (`Shared/Modules/UsageMetrics.swift`): 이 기기의 로컬 누적 카운터
  (완주 횟수·관리한 시간 등). `AnalyticsManager.log`가 단독으로 갱신한다.
- **ActivityReporter** (`Rereminder/Modules/ActivityReporter.swift`): 수집 정책(쓰로틀·킬스위치)
  + 허브 조회/기간별 집계. 전송 엔진은 LeeoKit `LeeoUsageReporter`.
- **UsageInsights** (`Rereminder/Modules/UsageInsights.swift`): 퍼널·리텐션·분포 계산(순수 함수,
  유닛 테스트 대상 — `RereminderTests/UsageInsightsTests.swift`).
- **UsageStatsView** (`Rereminder/Views/UsageStatsView.swift`): 마스터 모드 전용 대시보드
  (설정 → Info의 버전 행 7번 탭 → Help에 노출). 피드백 인박스로 이어진다.
- **UsageChartViews** (`Rereminder/Views/Components/UsageChartViews.swift`): 통계 화면의 차트 조각
  (분포·퍼널·비율·나열·리텐션). 규칙 — **한 차트에 축은 하나**(단위가 다른 값은 겹치지 말고 피커로
  갈아 끼운다), 계열이 하나면 색도 하나(테마 강조색), 값은 막대에 직접 적는다. 색으로 계열을
  나누는 건 리텐션(D1·D7·D30)뿐이고 그 3색은 색각 이상 검증을 통과한 고정 조합 + 점 모양까지
  다르게 쓴다 — **임의로 바꾸지 말 것.**
- **주로 쓰는 알림 개수**: `alertsMax`(최대값)만으로는 "한 번 해 봤다"와 "늘 그렇게 쓴다"가
  구분되지 않아, 실행마다 개수를 세는 히스토그램(`UsageMetrics.AlertRun` → `alertRuns.*`)을 함께
  보낸다. 화면은 **실행 기준 / 사람 기준**을 피커로 갈아 끼워 본다(`UsageInsights.alertRunDistribution`).
- **UserSegmentListView** (`Rereminder/Views/UserSegmentListView.swift`): 설치를 결제까지의
  거리로 나눠 한 명씩 보는 명단(익명 ID 앞 8자리). 판정은 하지 않고 `UsageInsights` 결과만 그린다.
- **결제 퍼널은 이벤트가 아니라 스냅샷으로 센다.** 이 앱의 결제는 "알림을 몇 개까지 켜나"로
  갈리므로(무료 1개 → 5+5 체험 → 결제), 통계도 **알림 한도까지 남은 거리**를 잰다:
  `PaymentStage`(pro/blocked/nearLimit/trialing/demand/freeFit/dormant) → 퍼널 6칸 →
  결제 후보 명단. 이벤트는 이름당 6시간 쓰로틀 + 과거형이라 "지금 몇 명"을 못 센다.
  **한도 상수(5+5·무료 1개)는 앱에서 계산해 보내지 말 것** — 원자료(`trial.prealerts`,
  `alertsMax` 등)만 보내고 해석은 `UsageInsights`가 한다. 설계는 `docs/USAGE_STATS_HUB.md`.
- **FeatureTips** (`Rereminder/Modules/FeatureTips.swift`): 기능 발견용 TipKit 팁.
  원칙 — 써 본 뒤에 뜨고(완주·시작 도너), 이미 쓰는 기능이면 안 뜨고(`hasUsed*` 파라미터),
  한 화면에 하나씩. 지금은 발표 모드(완주 2회+), 템플릿 저장(시작 3회+) 둘.
  기기별 활용 안내는 팁이 아니라 온보딩 마지막 장과 설정 > Help 가 담당한다.
- **DeviceOwnership** (`Rereminder/Modules/DeviceOwnership.swift`): "워치·맥 있으세요?"를 타이머가
  막 돌기 시작한 순간에 한 번 묻고(워치 → 하루 뒤 맥), 답을 설정 > **내 기기**에 저장한다.
  원칙 — **없다고 한 기기는 질문도 안내도 다시 꺼내지 않는다.** 있다고 했는데 아직 그 기기에서
  안 써 봤으면 타이머를 걸 때 가끔(5회 간격, 최대 3회) 토스트로 권한다.
  페어링된 워치(`WCSession.isPaired`)·Mac Catalyst 실행은 묻지 않고 `confirmOwned`로 확정한다.
  워치에서 조작이 오면 `markUsed` + `watchSyncUsed` 이벤트(그 전까지 워치 사용 지표가 늘 0이었다).
  ⚠️ 안내 주기를 "시작 횟수 % 5 == 0"으로 만들지 말 것 — 카운터 증가와 판정이 같은 순간에 일어나
  한 칸 어긋나면 그 차례를 통째로 건너뛴다. "지난번 이후 몇 번 더 걸었나"로 잰다
  (테스트: `RereminderTests/DeviceOwnershipTests.swift`).
- **DevicePresence** (`Rereminder/Modules/DevicePresence.swift`): "내 맥에서 지금 이 앱이 켜져
  있나"를 iCloud 키-값 저장소로 확인한다. 앱이 앞에 있는 동안 5분마다 표시(기기 ID·종류·이름·시각)를
  남기고, 다른 기기가 그걸 읽어 10분 안쪽이면 **연결됨**으로 본다.
  **타이머 동기화 스냅샷(`cloudTimerSnapshot`)도 증거로 함께 읽는다** — 동기화는 멀쩡히 되는데
  "연결 안 됨"이라고 말하면 거짓말이다. 그래서 스냅샷에 `sourcePlatform`을 함께 싣는다
  (2.1.0 이하가 남긴 스냅샷은 종류를 알 수 없어 세지 않는다 — 양쪽 다 올라오면 해결된다).
  **맥에서는 앱이 뒤로 가도 표시를 멈추지 않는다**(메뉴 막대로 쓰는 앱이라 창이 뒤에 있어도 사용 중).
  ⚠️ 여기서 "연결됨"은 실시간 연결이 아니라 **최근에 켜져 있었다**는 뜻이다(KVS는 앱을 못 깨운다).
  창은 심장박동 간격의 두 배 — 한 번 놓쳤다고 깜빡이면 안 된다. 기기 ID는 `CloudTimerSyncManager`와
  **같은 값**을 쓴다(따로 만들면 한 기기가 둘로 보인다).
  워치는 이 경로가 아니라 `WatchConnectivityManager.linkStatus`가 답한다 — **페어링 + 워치에 앱 설치**
  까지만 본다(`WatchLinkStatus.resolve`).
  ⚠️ **`isReachable`을 판정에 넣지 말 것.** iOS에서 그 값은 "워치 앱이 지금 화면에 떠 있다"에 가깝고,
  타이머는 `updateApplicationContext`로 워치 앱이 꺼져 있어도 넘어간다 — 도달성으로 판정했더니
  **동기화가 되는 중에도 "연결 안 됨"** 이 떴다(2.1.1에서 고침, `DevicePresenceTests`).
  설정 > **내 기기**에서 "있어요"라고 한 기기에만 상태 심볼이 붙는다.
- **FeedbackNudge** (`Rereminder/Modules/FeedbackNudge.swift`): 앱이 먼저 의견을 묻는 경로
  (5회째 실행 → 이후 20회 간격, "다시 보지 않기"=6개월 유예, 만족도 게이트에 양보).
  통계가 "어디서 떨어지는지"를 말해 준다면 이유는 이 경로로 들어온다.
  ⚠️ **`launchCount` 는 프로세스 실행당 1 씩만 오른다** — 홈에 다녀오는 것은 세지 않는다.
  그래서 하루 한 번 여는 사용자에게 이 숫자는 곧 **날수**다. 10/40 이던 시절에는 첫 질문까지
  열흘, 다음까지 또 40일이 걸려 **대부분이 그전에 앱을 지웠다**(피드백이 거의 없던 이유).
  ⚠️ 반대로 더 줄이지도 말 것 — 양보 순서를 지키는 안내가 이미 여럿이라(기기 질문·반복 감지·
  창단 후원자·다음 자리 예약) 더 자주 물으면 앱을 열 때마다 무언가 뜨는 앱이 된다.
- ⚠️ **피드백 창구를 Help 안에 두지 말 것.** 2.2.4 까지 "Send Feedback" 은 설정 > **Help**
  섹션의 여섯 번째 줄이었는데, 그 섹션은 부제까지 "첫 실행 안내가 전부 여기 있습니다"라
  **사용법 문서로 읽힌다** — 불만이 있는 사람은 도움말을 열지 않는다. 지금은 Help 앞에
  독립된 **Feedback** 섹션이 있고, Instagram DM 도 같이 옮겼다(둘 다 "개발자에게 말 거는" 줄).
- ⚠️ **워치에는 피드백 창구를 만들 수 없다** — LeeoKit 의 `Package.swift` 플랫폼이
  iOS/macOS/macCatalyst 뿐이라 `LeeoFeedbackView` 가 워치 타겟에서 아예 컴파일되지 않는다.
  만들려면 LeeoKit 에 watchOS 지원을 먼저 넣어야 한다.
- ⚠️ 개발자 전용 화면은 `Text(verbatim:)`으로 쓴다. `Text("한글")`·`Picker("", …)`·
  Charts의 `.value("한글", …)` 리터럴은 문자열 카탈로그에 추출돼 다국어 게이트를 막는다.
  동적 키(`guide_*`)·플랫폼 조건부 문자열은 카탈로그에서 `extractionState: manual`로 둘 것
  (그러지 않으면 빌드마다 stale로 찍혀 predeploy가 실패한다).

### Live Activity 버튼 (일시정지·재개·정지)

다이나믹 아일랜드·잠금화면의 세 버튼. **인텐트 파일의 타겟 멤버십이 이 기능의 전부다.**

- ⚠️ **`LiveActivityIntent` 는 위젯 확장이 아니라 앱 프로세스에서 실행된다.**
  Apple: *"the system runs the app intent in the app's process. Make sure to add your custom
  app intent to your app target."* 그래서 인텐트 타입이 확장 타겟에만 있으면 시스템이 앱에서
  그 인텐트를 못 찾아 **버튼을 눌러도 아무 일도 일어나지 않는다** — 2.2.0 까지 재생·정지가
  죽어 있던 이유이고, 코드 주석은 반대로("확장에서 돈다") 적혀 있었다.
- 그래서 세 인텐트는 `Shared/Intents/LiveActivityIntents.swift` 에 있고 **앱·확장 양쪽에서
  컴파일된다**(확장에도 있어야 위젯의 `Button(intent:)` 가 타입을 참조할 수 있다.
  양쪽에 있으면 Apple 은 앱 쪽 것을 실행한다). 확장 멤버십은 pbxproj 의
  `Exceptions for "Shared" folder in "RereminderAlarmExtension" target` 에 적혀 있다 —
  **파일을 옮기거나 이름을 바꾸면 이 목록도 함께 고칠 것.**
- **검증법** (30초): 빌드한 뒤
  `Rereminder.app/Metadata.appintents/extract.actionsdata` 에
  `PauseIntent`·`ResumeIntent`·`StopIntent` 가 있는지 본다. appex 에만 있으면 깨진 것이다.
  ```bash
  grep -o 'PauseIntent' <빌드경로>/Rereminder.app/Metadata.appintents/extract.actionsdata
  ```
- 버튼이 앱에 닿는 길은 두 겹이다(`LiveActivityCommand`):
  ① 앱 그룹에 명령을 남기고 ② `NotificationCenter` 로 알린다.
  앱이 인텐트 때문에 백그라운드로 막 깨어난 참이면 화면(`TimerViewModel`)이 아직 없어서
  ②는 아무도 못 받는다 — 그 경우는 다음에 앱이 앞으로 나올 때
  `applyPendingLiveActivityCommand` 가 ①을 읽어 적용한다.
- **"앱이 받았나"는 기록이 지워졌는지로 판정한다.** 받은 쪽(`TimerViewModel` 의 옵저버)이
  처리했으면 `LiveActivityCommandStore.clear()` 를 부르고, `dispatch()` 는 그걸 보고 `true` 를
  돌려준다. `false` 일 때만 인텐트가 표시를 앞질러 바꾼다
  (`markPaused`/`markResumed`/`endAll`). 이 핸드셰이크가 깨지면 둘 중 하나가 난다 —
  진짜 상태를 어림값이 덮거나, 눌러도 화면이 그대로거나.
  (`NotificationCenter.post` 는 동기라서 `dispatch()` 가 돌아온 시점이면 옵저버는 이미 다 돌았다.)
- 상태에 맞지 않는 명령은 **처리하지 않고 기록도 남겨 둔다** — cold launch 로 타이머를 아직
  복원하기 전일 수 있고, 그때는 복원 뒤에 적용되어야 한다.
- 테스트: `RereminderTests/LiveActivityCommandTests.swift`

### Live Activity 생김새 — 앱과 같은 색 체계
잠금화면·다이나믹 아일랜드는 **앱과 같은 색 규칙**을 쓴다. 예전에는 여기만 초록(재개)·주황
(일시정지)·빨강(정지) 세 원색을 `.borderedProminent` 사각 버튼으로 칠하고 keyline 도 주황
고정이라, 앱을 보다가 잠금화면을 보면 **다른 앱처럼** 보였다.

- 진행·강조 = **사용자가 고른 테마 강조색**. ⚠️ 확장은 `UserDefaults.standard` 를 읽지 못하므로
  (자기 컨테이너를 본다) 앱이 테마를 바꿀 때마다 **앱 그룹에 hex 를 한 벌 적어 둔다**
  (`SharedAccent`). `ThemeManager` 의 `didSet` **과 `init` 양쪽**에서 쓴다 — init 에서는 didSet 이
  돌지 않아, 그것만 빼먹으면 업데이트 직후 잠금화면만 기본색으로 남는다.
- 버튼은 **동그라미**, 색도 앱과 같다: 정지 `DSColor.negative`(빨강 ■, 왼쪽) / 일시정지
  `DSColor.negativeSoft`(주황) / 재개 `DSColor.positive`. 배치도 앱의 원 안과 같은 순서다.
- ⚠️ **주황을 진행 표시에 쓰지 말 것** — 이 앱에서 주황은 알림 종의 색이다.
- ⚠️ 카운트다운은 **`Text(timerInterval:countsDown:)`** 으로 그린다.
  `Text(endDate, style: .timer)` 는 잠금화면의 큰 글씨에서 iOS 가 **"8 minutes" 같은 자연어**로
  대체해 버려 초가 사라진다(다이나믹 아일랜드 컴팩트에서는 "9:10" 으로 나와 더 헷갈렸다).
- ⚠️ **아이폰 쪽 일시정지 중의 `timerEndDate` 는 멈추기 전에 끝날 예정이던 시각이다.** 거기서 지금을 빼면 멈춘 시간만큼
  깎인 값이 나온다. 남은 시간은 `timerPausedRemaining`(`TimerEngine.pausedRemainingKey`)에 따로 적고, 엔진 복원과
  홈 화면 위젯이 그것을 읽는다(2026-12-02, 껐다 켜면 남은 시간이 줄던 문제).
- `Color(hex:)` 는 `SharedAccent.swift` 에 있다(예전엔 `ThemeManager` 안). ⚠️ 그 파일은 앱·위젯
  확장·**App Clip** 세 타겟에 모두 들어가야 한다 — 클립도 `ThemeManager` 를 쓰므로 빠지면
  클립 빌드가 깨진다.

### 제어센터·홈 화면 위젯에서 바로 시작 (QuickStart)
`Shared/Modules/QuickStartShelf.swift`(목록·요청) + `Shared/Intents/QuickStartIntents.swift`(`StartSavedSetupIntent`)
+ `Rereminder/Modules/QuickStartPublisher.swift`(앱이 목록을 적는다) + `RereminderAlarm/QuickStartControl.swift`.

- 제어센터 버튼 하나 = 저장한 설정 하나(길게 눌러 고른다, 안 고르면 가장 자주 쓰는 것). 홈 화면 위젯은
  **쉬는 동안** 저장한 설정을 칸으로 보여 준다(작은 1 · 중간 2 · 큰 4, `SetupTile`: 앱 아이콘과 같은 링(`IconDial`) 가운데 큰 시간 + 아래 ▶ 이름). ⚠️ 칸을 늘리지 말 것 — 2·4·6 일 때 찌그러져 보였다. 앱이 지은 이름이면 둘째 줄은 알림 시각만이다(`QuickStartPublisher.tileName`), 제어센터 제목은 시간이다. 도는 동안은 같은 링이 남은 만큼만 색을 남기고(1분마다 타임라인 항목) 가운데 `Text(timerInterval:)` 이 센다.
  ⚠️ **위젯은 앱 아이콘과 같은 그림이다**(`RereminderAlarm/IconDial.swift`, 2026-11-15): 아이콘 바탕(`IconBackdrop`), 굵은 구간 색 링, 알림 자리의 흰 노브 + 그 구간 색 종, 둥근 양 끝. 아이콘을 바꾸면 이것도 맞출 것.
  순서는 즐겨찾기 → 쓴 횟수 → 최근 사용(`QuickStartPublisher.ordered`).
- ⚠️ **시작은 🔖 시트에서 누른 것과 똑같은 길(`apply(template:)`)이다.** 결제·권한 판정을 위젯 쪽에 따로 두지 말 것 —
  같은 템플릿이 앱과 위젯에서 다르게 동작하게 된다. 불러오기는 누구에게나 열려 있어 판정이 없다(`QuickStartTests`).
- ⚠️ 누르면 **앱이 열리며** 시작한다(`supportedModes = .foreground`). 화면 없이 시작하는 길을 따로 만들지 말 것 —
  권한 경고·Live Activity·예약·기록이 한 길에 묶여 있다. 그래서 인텐트는 **앱·확장 양쪽**에서 컴파일된다
  (앱 타겟에 없으면 눌러도 아무 일도 없다. 클립키보드 `docs/engineering/CONTROL_CENTER_APP_LAUNCH.md`).
  검증: `Rereminder.app/Metadata.appintents/extract.actionsdata` 에 `StartSavedSetupIntent` 가 `supportedModes: 2` 로 있어야 한다.
- 위젯 고르는 화면(`context.isPreview`)·자리표시는 저장한 설정이 없으면 예시 넷을 보여 준다(시드 라벨 번역 + 시스템 길이 표기). 놓인 뒤에는 실제 목록만. 🔖 시트는 기본 설정(10분)도 저장할 수 있다.
- 목록은 앱이 앱 그룹에 가볍게 적는다(확장에는 `Timer` 모델이 없다). 화면이 뜰 때와 **뒤로 갈 때** 적는다.
  id 만 믿고, 누르면 앱이 스토어에서 다시 읽는다.
- 요청은 기록(콜드 런치) + 알림(떠 있을 때) 두 겹이고 한 번만 꺼내진다. **60초**가 지난 요청은 버린다.
  받는 자리는 `TimerUnifiedView.startRequestedSetupIfAny` — 복원 **뒤**, 도는 타이머가 있으면 덮지 않는다.
- ⚠️ 인텐트 이름·매개변수를 바꾸면 `QuickStartShelf.controlKind` 를 올릴 것(옛 컨트롤이 죽은 채 남는다).
  2.3.5 까지의 `RereminderAlarmControl` 은 Xcode 템플릿 그대로라 iOS 26 에서 눌러도 아무 일도 없었다 — 지웠다.
- 제어센터는 시뮬레이터를 믿을 수 없다. 실기기에서 확인한다. 지표: `quick_start_used`.

### Siri · 단축어 (2026-12-08)
`Shared/Intents/TimerIntents.swift`(App Shortcuts 목록) + `Rereminder/Modules/TimerStatusIntents.swift` + `QuickStartPublisher.swift`(`SavedSetupEntity`·`OpenSavedSetupIntent`).
- 앱을 열지 않고 답한다: **남은 시간**(남은 분 `Int`, 다음 알림 시각을 함께 말한다) · **끝나는 시각**(`Date`) · **대본 읽는 시간**(글을 받아 초 `Int`, `ScriptTiming`). 상태는 엔진이 앱 그룹에 적은 값(`SiriTimerStatus.read`, 위젯과 같은 키)이다.
- 앱을 연다: 시작(분)·정지·일시정지·재개, **저장한 설정 시작**(문구에 `${target}`, 위젯과 같은 길 `QuickStartShelf.request`).
- ⚠️ 대본 읽는 시간은 Pro(또는 무료 기간)에서만 답한다 — 대본이 세션 모드(Pro) 기능이라서. 칸을 바꾸면 `ScriptReadingTimeIntent` 를 고칠 것.
- 문구는 `AppShortcuts.xcstrings`, 제목·대답은 `Localizable.xcstrings` 에 25개 언어. App Shortcut 은 9개(상한 10). 테스트: `SiriTimerStatusTests`

### 맥에서 건 타이머가 주머니 속 아이폰에도 (CloudTimerRelay, 2026-12-03)
`Rereminder/Modules/CloudTimerRelay.swift`. KVS(`CloudTimerSyncManager`)는 앱을 깨우지 못해, 맥에서 걸면 아이폰은 앱을 열 때까지 몰랐다.
- 보내는 쪽: KVS 에 적을 때(`onPushed`) 같은 사전을 CloudKit private DB 레코드 `ActiveTimer`(필드 `payload`, JSON 문자열) 하나에 덮어쓴다.
- 받는 쪽: `CKQuerySubscription` 의 조용한 푸시 → `RereminderAppDelegate` → 레코드를 읽어 `CloudTimerSyncManager.apply`. 화면이 있으면 평소대로, 없으면(뒤에서 깨어난 실행) 엔진 하나로 알림만 깐다(`onSnapshotWithoutScreen`). 화면이 서면 그 엔진의 틱은 멈춘다(`screenDidAppear`).
- ⚠️ 판정(자기 것 무시·더 새 것만)은 `apply` 한 곳이다. 두 길이 각자 거르지 말 것.
- ⚠️ 레코드 타입을 Production 에 배포해야 출시 빌드에서 돈다(`docs/OPERATIONS_CHECKLIST.md` 11번). 킬스위치·세이프 모드·스크린샷 실행에서는 켜지 않는다.

### 정한 시각에 시작 (ScheduledStart, 2026-12-03)
`Rereminder/Modules/ScheduledStart.swift` + 시간 시트 ▸ **정한 시각에 시작** + 원 아래 줄(취소).
- 예약하는 순간 알림(시작·예비·종료)을 미리 깐다(`TimerEngine.scheduleAhead` — 경과를 음수로 넘긴다). 앱이 꺼져 있어도 제시각에 울린다.
- 앱은 그 시각에 깨어나지 못한다 — 그 뒤에 열면(콜드 런치·전경 복귀·앞에 있으면 그 시각) `adoptScheduledStartIfDue` 가 **그 시각부터 돈 타이머로** 이어받는다(`start(startedAt:)`, 지난 알림은 울리지 않는다).
- 예약은 하나, 이 기기에만. 손으로 다른 타이머를 걸면 물러난다(`TimerViewModel.start`). 도는 타이머를 덮지 않는다.
- ⚠️ 잠금화면 Live Activity 는 앱을 열기 전에는 뜨지 않는다. 캘린더 권한은 쓰지 않는다(사용자 결정).

### 대본 읽는 시간 · 대본에 구간 맞추기 (ScriptTiming, 2026-12-03)
`Rereminder/Modules/ScriptTiming.swift`. 대본 시트(`SectionScriptSheet`)에 "소리 내어 읽으면 약 M:SS", 구간과의 차이, 말 빠르기(느리게·보통·빠르게, 기기에 남는다), **M:SS로 맞추기**(그 구간만 길이를 바꾼다, `setSectionLength`). 시간 시트 구간 칸(세션 모드)에 **대본 길이에 맞추기**.
- 기준: 한국어 분당 280자 · 일본어 350 · 중국어 230(공백·문장부호 제외), 띄어 쓰는 언어는 분당 140단어. 숫자·한중일 글 속 로마자 약어는 소리 나는 만큼 늘리고, 장표 경계(빈 줄)마다 2초.
- ⚠️ 어림이다 — 문구에 "정확히"라고 쓰지 말 것. 맞춘 길이는 5초 단위로 올리고 10초 아래로 두지 않는다. 도는 중에는 맞추기 버튼이 없다.
- 구간 길이는 **초 단위까지** 고를 수 있다(길이 메뉴 ▸ 초까지 직접 정하기, `ExactLengthSheet`). − + 는 여전히 1분(1분 아래 10초) 단위다.
- 테스트: `ScriptTimingTests`, `ScheduledStartTests`

### 맥 글자 크기 · 대본을 맥에서 쓰고 아이폰과 맞추기 (2026-12-04)
제보: "맥앱일 때 글자가 너무 작다 · 스크립트를 편집하기 쉽게 · 아이폰과 동기화가 잘 되게".
- **맥 화면 배율**(`Rereminder/Modules/MacTextSize.swift`): 창 안의 화면 전체를 1.2배로 연다(`macZoom`, 좁게 배치한 뒤 키운다). 보기 ▸ 글자 크게 · 작게 · 기본 크기(⌘+ · ⌘− · ⌘0), 1.0~1.8배, 이 맥에만 남는다(`mac.textSize`).
  ⚠️ `dynamicTypeSize` 로 키우지 말 것 — "Mac에 최적화"(기기 종류 6)는 그것을 무시해 본문이 13pt 에 묶인다. 예전의 `.environment(\.dynamicTypeSize, .xLarge)` 는 아무 일도 하지 않았다(스크린샷으로 확인).
  시트는 따로 뜨는 창이라 배율이 닿지 않는다 — 대본 시트는 글꼴을 같은 배율로 직접 키운다(본문 13pt × 배율, 글 칸 16pt × 배율). 글 칸(`TextEditor`)에 배율 변환을 걸면 글자가 흐려진다.
- **대본 시트**(`SectionScriptSheet`): 구간 목록을 받아 시트 안에서 앞뒤 구간으로 넘기며 쓴다(‹ › · ⌘[ · ⌘], `1 / 3`). ⌘Return · Esc 로 닫는다(글은 쓰는 대로 저장된다). 맥은 넉넉한 크기(`presentationSizing(.page)`)로 연다.
- **구간 이름·대본 동기화**(`Rereminder/Modules/SectionTextSync.swift`): iCloud 키-값 저장소 키 `sectionText.v1` 하나에 한 벌. **더 나중에 고친 쪽이 이긴다**(`decide`, 순수 함수). 쓰는 동안은 1.5초 쉬면 보내고, 앱이 뒤로 가면 바로 보낸다. 받는 쪽은 앞으로 올 때·저장소가 바뀔 때 맞춘다.
  ⚠️ 빈 기기는 올리지 않는다(다른 기기의 대본을 지운다). 업데이트 전부터 있던 글은 시각이 없어 처음 켤 때 지금 시각을 찍어 올린다. 받은 글은 기기에 남기되 다시 올리지 않는다(`applyRemoteSectionText`).
  ⚠️ 구간 **번호**로 맞춘다 — 두 기기의 알림(구간 경계)이 다르면 대본이 다른 길이의 구간에 붙는다. 키-값 저장소는 앱 전체 1MB 라 512KB 넘는 글은 보내지 않는다. 킬스위치·세이프 모드·스크린샷 실행에서는 켜지 않는다.
- 테스트: `SectionTextSyncTests` (10개)

### 맥 메뉴 막대에서 바로 걸기 · 포모도로 (2026-11-25)
제보: "While coding" 한 줄. 코딩하는 사람은 에디터를 떠나지 않고 건다.
- 메뉴 막대(`RereminderMenuBar/MenuBarController.swift`)는 **열 때마다** 메뉴를 다시 짠다(`menuNeedsUpdate`). 쉬는 동안: 저장한 설정(위젯과 같은 순서·이름) → 포모도로. 도는 동안: 일시정지·정지.
  목록은 `QuickStartPublisher.publish` 가 `MenuBarManager.setSetups` 로 넘긴다(맥은 창이 `.inactive` 로 갈 때도 적는다).
  ⚠️ **창을 닫아도 된다.** 화면 상태(`screenVM`)는 창과 함께 사라지므로 메뉴는 화면을 부르지 않는다 — 시작은 위젯과 같은 요청(`QuickStartShelf.request`, 포모도로는 id `pomodoro`),
  일시정지·정지는 잠금화면 버튼과 같은 명령(`LiveActivityCommand`)이다. 받는 화면이 없으면 `requestSceneSessionActivation` 으로 창을 다시 열고, 창이 뜨면서 요청·명령을 꺼내 처리한다.
  메뉴 막대 제목은 번들이 `endDate` 로 스스로 1초마다 센다(창이 없어도 흐른다). 도는 타이머는 덮지 않는다.
- **포모도로**(`Rereminder/Modules/Pomodoro.swift`)는 새 장치가 아니라 구간 25:00 + 5:00 × 4 의 이름이다. 시간 시트 ▸ 구간 칸 맨 위 줄이 채우고(적용은 사람이), 시작 버튼 길게 누르기·메뉴 막대는 바로 건다(`startPomodoro`). 세션 모드에는 없다.
- **구간 끝의 알림 문구**: 구간 목록의 각 줄 아래 🔔 칸에 그 구간이 끝나며 울릴 말을 적는다. 비워 두면 기본 문구("5분 남았습니다")가 자리표시로 보이고 그대로 나간다. 문구는 구간(`Interval.message`)을 따라다니다 적용할 때 그 자리의 오프셋으로 `prealertMessages` 에 적힌다(세션 모드는 구간 이름이 문구를 만들어 손대지 않는다). 위 "알림 문구는 알림을 켜는 자리에서 쓴다" 절의 그 자리다.
- 메뉴에서 건 시작을 알림 권한 경고가 붙잡으면 앱 창을 앞으로 가져온다(`bringAppForward`) — 경고는 창에 떠서, 안 그러면 메뉴를 눌렀는데 아무 일도 없는 것처럼 보인다. ⚠️ 창은 `canBecomeMain` 으로 고른다(`windows.first` 는 메뉴 막대 창일 수 있다).
- 번들의 문구는 `Bundle.main.localizedString` 으로 읽어 카탈로그에 `extractionState: manual` 로 둔다("Open Rereminder"·"Quit Rereminder" 는 이번까지 번역이 없었다).
- 지표: 메뉴에서 건 시작은 위젯과 같은 `quick_start_used`, 포모도로는 `pomodoro_started`. 테스트: `IntervalListTests.test_pomodoroIsOneRingWithABreakBell`
- **단축키 · 항상 위에**(`Rereminder/Modules/MacTimerCommands.swift`, 제보 2026-11-28 "비주얼 타이머로 쓰기 좋은데 단축키가 조금 더 편했으면"): 앱 메뉴 **타이머** — ⌃⌥⌘Space 시작·일시정지(전역, 다른 앱에서도. Carbon 단축키라 손쉬운 사용 권한이 필요 없다) · ⌘. 정지 · ⌘↑/⌘↓ 1분 · ⌘1…⌘6 저장한 설정 · ⌥⌘P 포모도로 · ⌥⌘T 항상 위에(창을 다른 앱·스페이스 위에 띄운다, `mac.keepsOnTop`).
  ⚠️ ⌃⌥Space 로 바꾸지 말 것 — macOS 의 '다음 입력 소스 선택'이라 한영 전환과 겹친다. 거는 길은 메뉴 막대와 같다(`MenuBarManager.toggle`·`start`).
- **맥에서 쓰는 법 세 장**(`Rereminder/Views/MacWelcomeView.swift`, 맥에서만 한 번): 알림 켜기(권한 상태를 읽어 켜기 버튼·시스템 설정·'지속적' 팁) → 메뉴 막대 → 스페이스·창 닫기.
  새로 설치한 사람은 첫 그림 뒤에(알림 권한도 여기서 묻는다), 쓰던 사람은 앱을 열 때. 설정 ▸ 도움말 ▸ 맥에서 두번알림 쓰기로 다시 연다. 닫힐 때 본 것으로 적는다.
  ⚠️ 그 실행에서는 LeeoKit 만족도·한 문장 의견(`leeoSatisfactionCheck`)을 쉰다 — 1.2초 뒤 스스로 시트를 띄워 안내를 밀어냈다.
  ⚠️ 1.5초 늦춰 띄운다 — 맥은 창이 자리 잡는 동안 띄운 시트를 바로 닫았다.

### 워치 스마트 스택 — 손목에서 앱을 열지 않고 보는 자리
`RereminderWatchWidget/` (타겟 `RereminderWatchWidgetExtension`, 번들 ID
`com.xa.toki.watchkitapp.widget`). **워치 앱 안에 임베드된다** — `RereminderWatch.app/PlugIns/`.

⚠️ **아이폰 위젯(`RereminderAlarm`)을 아무리 고쳐도 손목에는 나타나지 않는다.** 스마트 스택에는
워치 앱의 확장만 올라가므로 별도 타겟이 필요하다. 2.2.2 까지 그 타겟이 없어서 사용자가 이 앱을
스마트 스택에 고정할 방법이 **아예 없었다**(실제로 들어온 피드백이다).

- 카드에서 가장 큰 숫자는 **전체 남은 시간**, 그 아래 한 줄은 **다음 알림까지**다.
  ⚠️ 그 한 줄을 빼지 말 것 — 빼는 순간 이 카드는 기본 시계 앱의 타이머 위젯과 구별되지 않는다.
  구간이 둘 이상이면 오른쪽 위에 `2/4`(`TimerSections`)가 붙는다.
- 가족은 넷 — `accessoryRectangular`(스마트 스택 카드) · `accessoryCircular` ·
  `accessoryInline` · `accessoryCorner`. 뒤 셋은 **워치 페이스 컴플리케이션**이기도 하다.
- **관련도**(`relevance()`, watchOS 11+): 타이머가 도는 동안(`RelevantContext.date(from:to:)`)만
  스마트 스택이 이 카드를 위로 올린다. 없으면 사용자가 직접 고정하지 않는 한 좀처럼 보이지 않는다.
- 탭하면 워치 앱이 열린다(`widgetURL` 없이 기본 동작). 타이머가 돌고 있으면 앱이 켜지면서
  `restoreFromSavedState` 가 실행 화면을 세우므로, 따로 딥링크를 만들지 않았다.

**상태를 넘기는 길** — `Shared/Modules/WatchTimerState.swift`:

- 위젯은 앱과 **다른 프로세스**라 `UserDefaults.standard` 로는 서로를 못 본다(각자 제 컨테이너를
  본다). 그래서 앱 그룹(`group.leeo.toki`)에 한 벌 적고 양쪽이 그것만 읽는다.
  ⚠️ 워치 앱(`RereminderWatch/RereminderWatch.entitlements`)과 위젯
  (`RereminderWatchWidget/RereminderWatchWidget.entitlements`) **양쪽에 같은 그룹**이 있어야
  한다 — 하나만 빠지면 위젯이 늘 "활성 타이머 없음"만 보여준다.
  (앱 그룹 컨테이너는 **기기마다 따로**다 — 아이폰과 이어지는 통로가 아니다. 아이폰↔워치는
  `WatchConnectivityManager` 가 담당한다.)
- ⚠️ **남은 시간을 저장하지 않는다.** 시작 시각만 적고 읽는 쪽에서 뺀다
  (`WatchTimerState.remainingSeconds`). 그래서 앱이 꺼져 있어도 카운트다운이 정확하고,
  초마다 저장하지 않아 배터리도 덜 쓴다.
- ⚠️ **카운트다운을 타임라인 항목으로 세지 말 것.** `Text(timerInterval:)`·
  `ProgressView(timerInterval:)` 로 **시스템이** 세게 하고, 항목은 표시가 실제로 바뀌는
  순간(알림 경계·종료 = `refreshDates`)에만 세운다. 초마다 항목을 만들면 위젯 갱신 예산을
  그날 안에 다 써 버려 정작 필요할 때 카드가 멈춘다.
- ⚠️ **일시정지 중에는 `endDate` 가 nil 이다** — 멈춘 채로 흘러가는 카운트다운은 거짓말이다.
  그때는 고정된 숫자(`TimeMapper.clockText`)를 그린다.
- ⚠️ `WatchTimerStore.clear()` 는 **앱 그룹과 옛 저장소를 다 지운다.** 옛 저장소(2.2.2 이하가
  쓰던 `UserDefaults.standard`)를 남겨 두면 `load()` 의 되돌아보기가 이미 끝난 타이머를 되살려
  손목에 **유령 카드**가 선다. 그 되돌아보기는 타이머가 도는 중에 업데이트한 사용자의 복원이
  끊기지 않게 하려고 있는 것이다.
- 워치 앱의 `TimerViewModel` 은 저장·복원에 **`WatchTimerStore` 한 곳만** 쓴다. 여기서 따로
  `UserDefaults.standard` 에 적으면 위젯은 다른 컨테이너를 보고 있어 그 변화를 영영 모른다.
- 상태를 적으면 `reloadWidgets()` 가 함께 돈다 — 떼어 놓으면 "앱에서는 멈췄는데 위젯은 계속
  도는" 상태가 남는다.
- 테스트: `RereminderTests/WatchTimerStateTests.swift` (15개)

**빌드 배선** (Xcode 없이 pbxproj 를 고칠 때 함께 볼 것):
- 워치 앱 타겟에 `Embed Foundation Extensions`(dstSubfolderSpec 13) 페이즈와 위젯 타겟
  의존성이 있어야 한다. 없으면 확장이 `.app` 에 들어가지 않아 **빌드는 되는데 위젯이 안 보인다.**
- 위젯 타겟이 `Shared/` 에서 가져다 쓰는 파일은 pbxproj 의
  `Exceptions for "Shared" folder in "RereminderWatchWidgetExtension" target` 에 적혀 있다
  (`WatchTimerState`·`TimerSections`·`AngleCalculator`·`AppName`).
  **파일을 옮기거나 이름을 바꾸면 이 목록도 함께 고칠 것.**
- 문구를 쓰려면 `Localizable.xcstrings` 도 그 타겟에 있어야 한다(같은 방식의 예외로 걸려 있다).

### 워치 cold launch 복원 — 되살린 타이머를 다시 걸지 않는다
앱을 완전히 껐다 켜면 `SettingView.onAppear` 가 `TimerViewModel.restoreFromSavedState()` 로
돌던 타이머를 되살려 `fullScreenCover` 로 띄운다. 그 화면은 새 타이머와 **같은 `TimerView`** 다.

- ⚠️ **`start()` 는 이미 걸려 있으면 아무것도 하지 않는다**(`guard startDate == nil`).
  이걸 부르는 곳은 `TimerView.onAppear` 하나인데, 거기에는 복원한 타이머도 실린다. 가드가
  없으면 `startDate` 가 지금으로 덮여 **30분 타이머가 껐다 켤 때마다 30:00 부터 다시 시작**했다
  (스마트 스택 위젯도 같은 값을 읽으므로 손목까지 되감겼다). `onAppear` 는 화면이 다시 그려질
  때도 오므로 복원이 아니어도 다시 걸면 안 된다.
- ⚠️ **끝난 타이머는 되풀이 알림이 아직 울릴 때만 되살린다**(`shouldRestore`). 그때 화면이
  필요한 이유는 하나 — **확인 버튼을 주기 위해서**다. 이걸 빼면 알림은 울리는데 앱을 열면
  설정 화면이 떠서 **끌 방법이 화면에 없다**(알림을 직접 탭하는 길만 남는다).
  반대로 조건 없이 되살리면 세 시간 전에 끝난 타이머가 "00:00" 으로 떠오른다.
  되살리지 않을 때는 치우고, 그러면 스마트 스택의 "완료" 카드도 함께 정리된다.
  ⚠️ 판정은 `shouldRestore` **한 곳**에서만 한다 — `hasSavedState()` 도 그걸 본다.
- ⚠️ **복원 화면은 `path` 로 닫히지 않는다.** `fullScreenCover` 로 뜨고 `path` 가
  `.constant([])` 라, 정지를 눌러도 화면에 갇혀 있었다. 그래서 `TimerView` 가 닫는 법
  (`onExit`)을 부르는 쪽에서 받는다 — 밀어 넣은 화면은 `path` 를 비우고, 복원 화면은
  `restoredTimerVM = nil`.
- 일시정지 상태로 껐다 켜면 멈춘 채로 복원되고, 재개할 때 `togglePause` 가 **앱이 꺼져 있던
  시간까지** `accumulatedPause` 에 더한다.

### 워치 실행 화면 — 둥근 사각 링 (원이 아니다)
`RereminderWatch/Views/TimerView.swift` + `Shared/DesignSystem/RoundedRectRing.swift`.

애플워치 화면은 **둥근 사각형**이라 원을 그리면 네 모서리가 통째로 남는다. 예전에는 지름 120pt
원을 **고정으로** 그렸는데, 40mm(162×197pt)에서는 그 낭비 때문에 **아래 동작 버튼 두 개가
화면 밖으로 잘려** 있었고 알림 라벨("10분")도 오른쪽 가장자리에 걸쳤다. 링을 테두리로 밀어내면
가운데가 통째로 남아 상태·시간·버튼이 다 들어간다(40mm·46mm 스크린샷으로 확인).

- ⚠️ **링 경로와 알림 종 위치는 `RoundedRectRing` 하나에서 나온다.** `Ring`(Shape)의
  `trim(from:0,to:t)` 이 끝나는 자리가 곧 `point(atFraction: t)` 여야 한다 — 따로 계산하면
  줄어드는 호의 끝과 종이 서로 다른 시각을 가리킨다. 둘 다 `segments(in:cornerRadius:)` 를 쓴다.
- **12시에서 시작해 시계 방향**이다(원형 링과 같은 문법 — 사용자가 다시 배우지 않는다).
- ⚠️ 둘레를 걸을 때 **길이 0인 조각(모서리 반지름 0)은 건너뛴다.** 안 그러면 t 와 상관없이
  첫 모서리 좌표가 나와 **종이 전부 한 자리에 몰린다**(`RoundedRectRingTests` 가 잡는다).
- ⚠️ **링은 안전 영역을 넘고, 글자는 넘지 않는다.** 둘 다 가장자리로 내보내면 상태 줄이
  시스템 시계와 겹쳐 읽을 수 없다. 가운데 묶음은 `Spacer` 로 늘리지 **않는다** — 늘리면
  상태 줄이 화면 맨 위로 붙어 같은 문제가 난다.
- 알림 종은 **점만** 찍는다. 테두리 위에는 라벨 자리가 없고, 몇 분 남았는지는 가운데 큰 숫자가
  말한다(그 숫자 = 이 구간 남은 시간 = **다음 알림까지**).
- 링은 iPhone 과 같은 **구간 색**으로 나뉜다. 구간 번호는 반드시
  `TimerSections.ringSectionIndex` 로 센다(자리 번호로 세면 진행 중에 색이 한 칸씩 밀린다).
- 끝나면(`isFinished`) 화면이 한 가지만 말한다 — 🔔 + `00:00` + **확인 버튼 하나**.
  ⚠️ 시간 표시는 `max(0,…)` 로 자른다. 음수를 그대로 넣으면 `formattedTimeString` 이
  분·초를 따로 나눠 **"-1:-5"** 같은 값을 낸다.
- ⚠️ **`SectionInnerRing`(원형 이중 링)은 이제 아무도 쓰지 않는다.** 워치가 마지막 사용처였고
  둥근 사각 링으로 옮기며 빠졌다(모양이 섞이면 어지럽고, 40mm 에서는 안쪽 링을 넣을 자리도 없다).
  **2026-09-05 에 파일을 지웠다 — 되살리지 말 것.**
- 진행 방향 화살표(">>")는 걷어냈다 — 사각 경로에서는 접선 방향 계산이 필요한데, 작은 화면에서
  얻는 것보다 어수선함이 크다.

### 확인할 때까지 알림 — 놓친 알림은 알림이 아니다
`Shared/Modules/EscalatingAlert.swift` + 설정 > 알림 > **타이머가 끝나면**.

이 앱을 쓰는 이유는 **놓치면 안 되는 시간**인데 진동 한 번은(특히 손목에서) 놓치기 쉽다.
그래서 종료 알림을 사용자가 **정지·다시 알림**을 누를 때까지 되풀이한다.

- ⚠️ **되풀이는 알림 하나를 반복시키는 게 아니라 여러 개를 미리 깔아 두는 것이다.**
  `UNTimeIntervalNotificationTrigger(repeats:)` 는 60초 미만을 허용하지 않고, 무엇보다
  **앱이 꺼져 있으면 반복을 멈출 방법이 없다.** 그래서 종료 시각 기준으로 필요한 만큼 미리
  깔고, 확인하는 순간 남은 것을 전부 걷어낸다.
- ⚠️ **알림 예약은 앱당 64개가 상한이고 예비 알림과 같은 주머니를 쓴다.** 넘치면 iOS 가 조용히
  앞의 것을 버려 **정작 중요한 종료 알림이 사라진다.** 그래서 `EscalationSchedule.maxAlerts`(24)
  로 뚜껑을 씌웠다 — 설정에 더 긴 간격·시간을 열어 줄 때 이 숫자를 함께 볼 것.
- ⚠️ **기본값은 꺼짐이다.** 이 앱은 잔소리가 되는 순간 지워진다 — 켠 사람에게만 간다.
- **기기 사이로 번지기**: 손목이 먼저 울리고(워치 = 언제나 `.primary`), 30초
  (`EscalationSchedule.crossDeviceDelay`) 동안 확인이 없으면 iPhone 이 합류한다.
  iPhone 이 `.secondary` 가 되는 조건은 **워치가 돌리는 타이머를 받아 왔을 때**
  (`TimerEngine.applyRemoteRunning`)이고, 직접 시작한 타이머는 `.primary` 다.
  ⚠️ 워치 시작을 받는 `onTimerStart` 에서 `timerVM.start()` 를 부르지 말 것 — `applyWatchRunning` 이 받는다.
  워치의 정지는 즉시 메시지 + 대기열(`transferUserInfo`, 멈춘 타이머의 시작 시각을 싣는다) 두 길로 간다. 대기열로 늦게 온 정지는
  아이폰이 **그 시각의 워치 타이머를 지금도 따라 돌릴 때만** 따른다(`onQueuedTimerStop`) — 아이폰에서 건 타이머를 멈추면 안 된다.
  ⚠️ 워치에서 온 정지를 따를 때는 "확인했다"를 되돌려 보내지 않는다(`stop(fromWatch:)`). 늦게 도착해 워치에서 곧바로 건 다음 타이머의 되풀이를 걷었다.
  ⚠️ 둘 다 primary 로 두면 동시에 울려 "번진다"는 뜻이 사라진다.
- ⚠️ **반대 방향(iPhone → 워치)은 성립하지 않는다.** 워치 앱은 폰이 시작한 타이머를 받아
  처리하지 않고, 무엇보다 **꺼져 있는 워치 앱은 알림을 미리 깔 수 없다.** 대신 iOS 알림은
  잠긴 아이폰에서 페어링된 워치로 시스템이 전달하므로 손목은 그 경로로 울린다.
- **어느 기기에서 눌러도 전부 멈춘다** — `EscalatingAlert.acknowledgeEverywhere()` 하나로
  들어온다(알림 버튼·알림 탭·앱 안의 정지). 다른 기기에는 `WatchConnectivityManager` 가
  **두 경로**로 보낸다: `sendMessage`(상대 앱이 떠 있을 때 즉시) + `transferUserInfo`
  (꺼져 있어도 큐에 쌓였다가 전달). ⚠️ 후자만 쓰면 즉시성이 없고, 전자만 쓰면 주머니 속 폰에는
  영영 닿지 않는다.
- ⚠️ **정지든 다시 알림이든 그냥 탭이든 전부 "확인"으로 본다.** 알림을 탭해 앱을 열었는데
  계속 울리면 그건 기능이 아니라 고장으로 읽힌다.
- **다시 알림**(5분)은 **이 기기에서만** 다시 부른다 — 다른 기기엔 "멈춰"가 간다.
- `AlertNotificationDelegate`(`Rereminder/Modules/`): ⚠️ **이게 없으면 iOS 는 알림 버튼을
  눌러도 앱에 아무것도 전달하지 않는다.** 2.2.2 까지 이 앱에는 알림 델리게이트가 아예 없었다.
  앞에 있을 때는 **종료·되풀이 알림만** 배너로 띄운다(예비 알림까지 띄우면 타이머를 보는 내내
  배너가 쏟아지는데 그 숫자는 이미 화면에 있다).
- 워치는 앞에 있을 때 `willPresent` 가 매번 햅틱을 울리므로 **되풀이 햅틱이 그냥 따라온다** —
  따로 반복 타이머를 두지 않는다.
- ⚠️ 종료·예비 알림 문구는 iPhone·워치가 **같은 카탈로그 키**를 쓴다. 예전에는 워치 쪽만
  영어 리터럴이라, 되풀이를 켜면 첫 알림은 영어로 뜨고 두 번째부터 한국어로 바뀌었다.
- `interruptionLevel = .timeSensitive` — 엔타이틀먼트가 없으면 조용히 `.active` 로 내려앉을 뿐
  예약이 실패하지는 않는다. 집중 모드를 뚫으려면 포털에서 켤 것(`docs/OPERATIONS_CHECKLIST.md` 6번).
  ⚠️ **포털에서 켜기 전에 엔타이틀먼트 파일을 먼저 고치지 말 것** — 서명이 실패해 빌드가 막힌다.
- 설정 키(`alertRepeatInterval`·`alertRepeatDuration`·`alertEscalateAcrossDevices`)는
  iPhone 에서 고르고 워치로 넘어간다. **양쪽이 같은 키를 읽고, 주인은 iPhone 하나다**
  (`applySettingsPayload` 는 워치에서만 적용된다 — 방향을 뒤집으면 워치의 옛 값이 아이폰이
  방금 고른 설정을 덮는다).
- ⚠️ **설정과 타이머 상태를 같은 application context 에 실어 한 번에 보낸다**
  (`WatchConnectivityManager.settingsPayload` + `syncSettings`). `updateApplicationContext` 는
  컨텍스트를 **통째로 갈아치우고 워치에는 마지막 한 벌만** 전달되므로, 설정을 따로 보내면
  그다음 타이머 상태 전송이 그것을 지운다 — 실제로 그래서 **아이폰에서 켠 되풀이가 손목에서는
  영영 꺼진 채로** 돌았다. 새 키를 워치에 보낼 때는 반드시 이 payload 에 얹을 것.
- 보내는 시점도 한 번이 아니다 — 설정을 바꿀 때뿐 아니라 **세션 활성화·워치 상태 변화**마다
  다시 밀어 넣고, **워치는 열릴 때 직접 물어본다**(`requestSettingsFromPhone` →
  iOS 의 `didReceiveMessage:replyHandler:`). ⚠️ 답장 변형을 지우면 워치가 물어볼 길이 사라진다.
- `applySyncPayload` 는 **아는 키만 골라 적는다.** 세 키가 다 있어야 적용하던 시절에는
  섞여 온 payload 하나만 어긋나도 통째로 무시됐다.
- ⚠️ **워치 `TimerViewModel` 의 `deinit` 에서 `stop()` 을 부르지 말 것.**
  `stop()` 은 예약 알림을 전부 걷고·아이폰에 "확인했다"를 보내고·저장 상태까지 지운다. 그런데
  `SettingView.destination(for:)` 는 화면을 다시 그릴 때마다 `TimerViewModel(...)` 을 새로 만들고
  `@StateObject` 가 그것을 버리므로, **돌고 있는 타이머의 알림이 그때마다 통째로 사라졌다.**
  같은 이유로 `TimerView.init` 은 뷰모델을 `@autoclosure` 로 받는다(사본을 아예 안 만든다).
- ⚠️ **`TimerView.onDisappear` 에서도 `scenePhase == .active` 일 때만 정지한다.** watchOS 는
  손목을 내리는 것만으로도 `onDisappear` 를 보내는데, 거기서 정지하면 예약이 다 걷혀
  **정작 끝날 때 아무 데서도 울리지 않는다.** 사용자의 정지는 `exitTimer()` 가 맡는다.
- 테스트: `RereminderTests/EscalatingAlertTests.swift` (15개),
  `RereminderTests/RoundedRectRingTests.swift` (9개)

### 반복 — 링 한 바퀴 × N회 (RoundSchedule)
`Shared/Modules/RoundSchedule.swift`(순수 계산) + `TimerEngine` + 시간 입력 시트 ▸ 구간 목록 ▸ **반복**. 제보(2026-11-16): 운동 1:00 + 휴식 0:30 을 40분.
- 링은 **한 회**만 정하고 횟수(`rounds`, 1~99)만 적는다. 종 54개를 늘어놓지 않는다. 시간은 처음부터 잰 경과 하나로 세고, 회 번호·회 안의 남은 시간은 거기서 나온다.
- 화면(가운데 숫자·링·구간 목록)은 **이 회**를 그린다. 가운데 시간 위에 회마다 점 하나(`RoundPips`, 2026-12-23): 끝난 회는 채운 점 · 지금 회는 긴 알약 · 남은 회는 빈 점 + `3 / 27`(걸기 전에는 전부 빈 점 + `× 27`). 점은 8회까지만 그리고 넘으면 글자만. 버튼이 물러나도 남는다. **거는 순간**과 회가 넘어갈 때 토스트 `Round 3 of 27`(넘어갈 때는 울린다). 글자만 있던 시절에 "걸어도 반복될 것 같지 않다"는 제보가 왔다. 확인: DEBUG `-screenshotScene running -screenshotRounds 4`.
- 회 끝은 짧은 알림(`Round 3 of 27 done`), **마지막 회만** 종료 알림·되풀이·AlarmKit 이다.
- ⚠️ **예약 알림은 앱당 64개다.** 회 알림은 가까운 것부터 `RoundSchedule.budget`(64 − 여유 4 − 종료 1 − 되풀이 몫)만큼만 깔고,
  회가 바뀔 때·앞으로 돌아올 때·복원할 때 지나간 만큼 다시 채운다(`topUpRoundNotifications`, 같은 일은 같은 식별자라 겹치지 않는다).
  앱이 멈춰 있으면 채울 수 없다 — 다 안 들어가면 시트가 "앱을 닫아 두면 N회째까지 울려요"라고 말한다(`lastCoveredRound`).
- ⚠️ 잠금화면 Live Activity·Mac(iCloud)·워치로는 **전체 길이 한 번, 알림 없이** 보낸다(`TimerViewModel.syncShape`). 받는 쪽은 회를 모르고, 앱이 멈춰 있으면 회가 바뀔 때 표시를 고칠 수 없다.
- 세션 모드에는 없다(구간을 한 번 지나가는 일이다). 템플릿 `Timer.rounds`(기본 1)·마지막 설정에 함께 저장된다.
- 워치: 손목 목록(`PhoneSetup.rounds`)에서 반복 설정을 고르면 알림 화면을 건너뛰고 바로 건다(알림 화면은 분 단위라 0:30 을 담지 못한다).
  워치 `TimerViewModel` 도 같은 `RoundSchedule` 로 세고 예약한다. 스마트 스택 위젯은 전체를 센다(`WatchTimerState.rounds`).
- 테스트: `RoundScheduleTests`

### 알림 권한이 꺼져 있으면 — 앱을 보는 동안엔 멀쩡해 보인다
제보(2026-10-05): *"화면을 끄면 잠금 화면이 울리지 않는다."* 권한이 거부돼 있으면 앱이 앞에 있는
동안은 토스트·소리가 나서 잘 되는 줄 알고, **화면을 끄는 순간 아무것도 울리지 않는다.**

- ⚠️ 시작 전 경고(`TimerScreenViewModel.holdForPermissionWarning`)가 예전엔 `useAlarmKit` 이
  켜져 있을 때만 떴다 — 기본값이 꺼짐이라 **아무에게도 뜨지 않았다.** 지금은 권한만 본다.
  일반·세션·템플릿 칩 시작 세 경로 모두 거치고, **한 번 실행에 한 번**만 묻는다.
- ⚠️ 권한 상태는 `scenePhase` 에서만 읽혀 콜드 런치엔 `.notDetermined` 로 남았다 —
  `setupOnAppear` 에서도 `checkNotificationPermission()` 을 부른다.
- **원 아래 한 줄**(`NotificationOffBanner` + 판정 `NotificationOffNotice`): 권한이 꺼져 있으면
  **어느 상태에서든**(도는 중에도) 묶음 맨 위에 선다. 누르면 **알림 설정 화면**으로 바로 간다.
  닫으면 **3일 쉬고 다시 나온다**(영영 닫히면 고장 난 채로 쓴다), 권한을 켜면 쉬는 기록을 지운다.
  ⚠️ Pro 권유가 아니라 `ProMention` 예산을 쓰지 않는다. 대신 이 줄이 서 있으면
  `RememberRecallLine` 이 물러난다 — 핵심 기능이 안 되는 사람에게 결제를 권하는 건 순서가 틀렸다.
- 지표: `notification_off_banner_shown` → `notification_off_banner_tapped`
- 테스트: `NotificationOffNoticeTests` (4개), `NotificationPermissionWarningTests` (5개)

### 진동 모드 — `sound = nil` 은 "조용히"가 아니라 "아무것도 없음"이다
설정 > 알림의 **소리 / 진동**(`RingMode`). 진동을 고르면 예전에는
`UNNotificationContent.sound` 에 `nil` 을 넣었는데, **그건 진동으로 바꾸라는 뜻이 아니라
알림을 조용히 전달하라는 뜻이다** — 소리도 **진동·햅틱도 없이** 알림 센터에만 쌓인다.
"진동으로 해 뒀는데 워치가 아무 반응도 없다"는 제보의 정체가 이것이었고, 되풀이 알림도
같은 값을 쓰므로 **되풀이가 걸려 있어도 조용했다.**

- **iOS**: 길이만 있고 소리는 없는 파일(`Shared/Silence.wav`)을 싣는다. 시스템은 정상적으로
  "울리는" 알림으로 취급해 진동을 주고 귀에는 아무것도 들리지 않는다.
  ⚠️ 번들에 파일이 없으면 시스템이 **기본 소리로 대체**하므로, 없을 때는 예전처럼 `nil` 로 둔다
  (App Clip 이 그 경우다 — 클립 타겟에는 이 리소스가 없다).
- **watchOS**: `UNNotificationSound(named:)` 이 **아예 unavailable** 이라 커스텀 음을 쓸 수 없다.
  그래서 `.default` 를 준다 — 애플워치는 **자기 무음 모드**가 소리/햅틱을 가르므로 그쪽이
  "진동"에 맞는 동작이고, 무엇보다 **울리기는 한다.**
- 앞에 있을 때(`willPresent`)는 iOS 가 `ring()` 으로 직접 진동을 울린다(무음 파일을 재생해 봐야
  아무 느낌이 없다). ⚠️ 워치 델리게이트는 **반드시 `.banner` 를 함께** 돌려줄 것 — 예전에는
  `[.sound]` 뿐이라(진동 모드에서는 `[]`) 앱을 보는 동안 알림이 통째로 사라져 **정지 버튼에
  닿을 길이 없었다.**
- ⚠️ **종료 알림에도 `categoryIdentifier` 를 붙인다**(iPhone `TimerEngine`·워치
  `NotificationService` 양쪽). 되풀이 알림에만 붙어 있어서 첫 알림에서 끄려던 사람은 버튼을
  찾지 못하고 다음 되풀이까지 기다려야 했다.

### 아이폰에서 건 타이머와 손목
- **아이폰 설정을 손목에서 고르고 고친다**(`Shared/Modules/PhoneSetups.swift`, 제보 2026-11-16): 아이폰이 저장한 설정(최대 12) + 지금 다이얼을 설정 payload 에 얹어 보내고(`QuickStartPublisher.publishToWatch`·`updateCurrentDial`), 워치 첫 화면의 **iPhone에서** 줄 → 목록(`PhoneSetupListView`) → 고르면 알림 화면이 그 값으로 채워져 열린다. 방향은 아이폰 → 워치 하나, 워치 알림 화면은 분 단위라 초가 붙은 알림은 가까운 분으로 맞춘다. ⚠️ 이 파일은 pbxproj 의 워치 예외 목록에 들어 있다.
- ⚠️ **아이폰에서 건 타이머는 워치 앱으로 넘어가지 않는다.** 워치는 `onTimerStart` 를 받지 않고(콜백은 아이폰 `TimerScreenViewModel` 만 건다), 손목에 닿는 길은 iOS 알림 전달뿐이다. 그 전달은 아이폰이 잠겨 있을 때만 일어나는데 타이머가 도는 동안 화면을 켜 둔다(`isIdleTimerDisabled`). 그래서 앱을 띄워 둔 채로는 손목이 조용하다(제보 2026-11-01). 사용자 문구에 "워치에서 따라 보세요"라고 쓰지 말 것.

### 끝나면 알람으로 울리기 (AlarmKit) — "크게" 는 소리 파일로 되는 일이 아니다
`Shared/Modules/RereminderAlarmManager.swift` + 설정 > 알림 > **끝나면 알람으로 울리기**.

제보: *"reminder sound를 크게 하고 끝에 반복시켜서, 꺼야만 쉬게 되도록 하고 싶다."*

⚠️ **일반 알림음으로는 이 요구를 만족시킬 수 없다.** `UNNotificationSound` 는 사용자의 알림
볼륨을 넘지 못하고 무음 스위치·집중 모드에 그대로 막힌다 — 소리 파일을 거칠게 바꿔 봐야
*더 거슬리는* 것이지 *더 큰* 것이 아니다. `defaultCritical` 은 Apple 심사가 필요한
엔타이틀먼트고 의료·안전용이 아니면 거의 나오지 않는다. 남는 정식 경로는 **AlarmKit** 하나다:
알람 볼륨, 무음·집중 모드 돌파, 정지를 누를 때까지 전체 화면.

- ⚠️ **기본값은 꺼짐이다.** 회의 중에 타이머를 건 사람에게 이게 기본으로 울리면 기능이 아니라
  사고다. 2.2.2 까지 `useAlarmKit` 의 기본이 `true` 였지만 **토글이 아무 일도 하지 않아**
  아무도 몰랐다(`RereminderAlarmManager` 는 2026-02 `17a13b6` 에서 껍데기만 남았는데 설정 화면은
  계속 "Enhanced Notifications (Recommended)" 라고 광고하고 있었다).
- ⚠️ **UN 알림을 대체하지 않고, 성공했을 때만 갈아탄다.** 예약은 비동기이고 권한이 없을 수도
  있다. 순서는 ① `TimerEngine.scheduleNotifications` 가 늘 하던 대로 UN 종료·되풀이 알림을 깔고
  ② AlarmKit 예약이 **성공한 뒤에야** 그것을 걷는다(`adoptAlarmKitFinishIfPossible`).
  뒤집으면 예약 실패 시 **종료 시각에 아무 데서도 울리지 않는다.**
- ⚠️ **이 기기가 직접 돌리는 타이머(`.primary`)에서만 갈아탄다.** 워치가 돌리는 것을 받아 온
  경우(`.secondary`)는 "손목 먼저, 30초 뒤 폰 합류" 사슬이 있는데 AlarmKit 은 종료 순간에 곧바로
  울려 그 순서를 깨뜨린다.
- ⚠️ **카운트다운을 AlarmKit 에 맡기지 말 것**(`schedule: .fixed` 를 쓰고 `.timer` 를 쓰지 않는다).
  `AlarmConfiguration.timer` 는 AlarmKit 이 **자기 Live Activity** 를 세우는데 이 앱은 이미
  제 것을 갖고 있어 같은 타이머가 잠금화면에 두 개 뜬다. AlarmKit 은 **울리는 순간**만 맡는다.
- ⚠️ **정지는 `stop`+`cancel` 둘 다** 불러야 한다 — `cancel` 은 울리는 알람을 멈추지 못하고
  `stop` 은 예약을 지우지 못한다. 그리고 이건 알림 센터가 아니라 시스템 알람이라
  `removePendingNotificationRequests` 로는 **절대 지워지지 않는다**(`cancelScheduledNotifications`
  에서 따로 걷지 않으면 타이머를 정지해도 종료 시각에 전체 화면 알람이 뜬다).
- 정지 버튼은 기존 `StopIntent`(`Shared/Intents/LiveActivityIntents.swift`)를 그대로 쓴다.
  검증법은 Live Activity 절과 같다 — `Rereminder.app/Metadata.appintents/extract.actionsdata` 에
  `StopIntent` 가 있어야 한다.
- 권한은 **설정에서 토글을 켜는 순간** 묻는다. 타이머를 시작하는 순간에 시스템 창을 띄우면
  그 타이머는 이미 놓친 것이다. 거부당하면 토글을 되돌린다 — **켜져 있는데 울리지 않는 것이
  가장 나쁜 상태다.** 문구는 `InfoPlist.xcstrings` 의 `NSAlarmKitUsageDescription`
  (예전에는 Info.plist 에 한국어 원문이 박혀 있어 영어·일본어 사용자에게도 한국어가 보였다).
- ⚠️ AlarmKit 은 **Mac Catalyst 에서 unavailable** 이고 App Clip 에는 없다 —
  `#if canImport(AlarmKit) && !targetEnvironment(macCatalyst) && !APPCLIP`. 반대편에는 언제나
  "못 걸었다"고 답하는 no-op 스텁을 둬서 UN 경로가 그대로 남는다.
- ⚠️ 옛 `Shared/Models/AlarmAttributes.swift` 는 **삭제됐다 — 되살리지 말 것.** 아무도 쓰지
  않는 죽은 코드였고, 무엇보다 `AlarmAttributes`·`AlarmPresentation`·`AlarmButton` 이라는
  **AlarmKit 의 실제 타입 이름을 그대로 가리고 있었다.**

### 조명으로 알리기 (HomeKit) — 앱이 떠 있을 때만
`Rereminder/Modules/HomeLightAlert.swift` + `Views/HomeLightSettingsView.swift`(설정 ▸ 알림). 제보(2026-11-26): "조명 색의 변화로 할 일을 알아차리기".
- 예비 알림이 울리면 고른 전구가 **이제 시작되는 구간의 색**(`HomeLightPlan.sectionShades`, `SectionPalette` 와 같은 순서·개수)으로, 끝나면 빨강. 색이 없는 전구는 두 번 깜빡인다.
  방식은 둘: 잠깐(4초) 바뀌고 돌아오기(기본) / 다음 알림까지 그대로. 바꾸기 전 값을 한 번만 떠 두었다가 정지할 때 돌려놓는다.
- ⚠️ **HomeKit 은 앱이 앞에 있을 때만 기기를 조작한다.** 그래서 `TimerEngine.onPreAlert`·`onFinish` 에만 붙였다(타이머 중 화면이 켜져 있어 대부분 이 경우다).
  화면이 꺼진 뒤를 맡으려면 홈 허브 자동화(`HMTimerTrigger`)인데, SDK 헤더 기준 **초는 0이어야 하고 최대 1분 늦게 돈다** — "1분 전"은 못 맞춘다. 1단계 사용을 본 뒤 정한다.
- ⚠️ 기본값 꺼짐, 권한은 설정에서 켜는 순간 묻고 거부되면 토글을 되돌린다. 집 목록은 타이머를 걸 때 미리 연다(`activateIfEnabled`) — 첫 종에서 열면 그 종을 놓친다.
- ⚠️ 포털 App ID(com.xa.toki)에 HomeKit 을 켜고(2026-11-26) 엔타이틀먼트를 넣었다(`entitlementReady = true`). 엔타이틀먼트를 지울 거면 이 값부터 false 로 — 엔타이틀먼트 없이 HomeKit 을 열면 조명이 안 바뀐다.
- visionOS 는 뺀다. 테스트: `HomeLightPlanTests`

### 다이얼 햅틱 — 값이 바뀔 때만 딸깍
`Rereminder/Modules/Haptics.swift`. 제보: *"Haptics are needed when adjusting timer."*

이 앱의 조작은 원 위에서 **각도**로 이뤄져서 손가락이 링을 덮는다. 값은 10초 단위로 스냅되는데
그 순간이 화면에만 나타나, 사용자는 자기가 값을 바꾸고 있는지조차 손으로 알 수 없었다
(온보딩 데모 한 줄 말고는 앱 전체에 햅틱이 **하나도 없었다**).

- ⚠️ **각도가 아니라 스냅된 값에 반응시킨다**(`TimeMapper.angleToSeconds`). 각도는 손가락을 따라
  연속으로 변하므로 각도에 걸면 초당 수십 번 울려 손목이 저리고 배터리를 먹는다.
- 드래그를 시작·끝내는 nil 경계에서는 딸깍하지 않는다 — 잡고 놓는 감각은
  `dialGrabFeedback` 이 따로 맡는다(잡을 때 가볍게, 놓을 때 스냅되므로 또렷하게).
- 기본값은 **켜짐**이다(iOS 다이얼의 기본 기대치라 없는 것이 결함으로 읽혔다). 끌 수 있어야
  한다 — 강의 중에 손목이 계속 떨리면 그건 방해다.
- 흰 핸들(`dialSpace`)과 종 노브(`alertSpace`) **양쪽에** 붙어 있다.

### "이런 것도 있어요" — 있는데 못 찾는 기능을 위한 자리
`Rereminder/Views/FeatureIntroView.swift`. 설정 > 알림 **맨 앞**과 설정 > Help 에서 들어간다.

들어온 제보 셋 중 **둘이 이미 있는 기능**이었다("끝날 때까지 반복해 줬으면" = `EscalatingAlert`,
"다이얼에 진동을" = 방금 만든 것). 설정 깊숙한 곳에 스위치로 놓여 있으면, 그게 필요하다고
느끼는 사람조차 있는 줄 모른다.

- 이 화면은 **안내이면서 동시에 설정**이다. 각 항목이 무엇을 해 주는지 한 문장으로 말하고
  **켜는 스위치를 바로 그 자리에** 둔다 — 읽고 나서 설정을 다시 찾아 들어가게 하면 거기서
  절반이 떨어진다. 설정 화면(`PersistentAlertSection`)과 **같은 키**를 본다.
- ⚠️ **카드마다 제목과 토글 문구를 갈라 둔다** — 제목은 "언제 나에게 필요한가"
  (무시할 수 없게 / 다이얼이 손끝에 걸리게), 토글은 기능 이름(끝나면 알람으로 울리기 /
  조절할 때 진동). 같으면 같은 줄이 두 번 있는 것처럼 보인다(실제로 그랬다).
- ⚠️ **자동으로 띄우지 않는다.** 이 앱에는 이미 양보 순서를 지키는 안내가 여럿 있고
  (기기 질문·피드백 넛지·반복 감지·창단 후원자·다음 자리 예약), 하나를 더 얹으면 앱을 열자마자
  무언가가 뜨는 앱이 된다. 여기는 **찾아오면 있는 자리**다.
- 테스트: `RereminderTests/FeatureSettingsTests.swift` (5개 — 기본값과 키 공유를 지킨다)

### 알림 배지 (종을 옮길 때 뜨는 툴팁)
⚠️ **메인 앱의 링 옆 배지는 지웠다**(`MarkerDragBadge` 삭제). 손가락에 가려 어떤 알림인지 안 보였다. 지금은 끄는 동안 원 가운데가 "5분 전"과 "시작 후 25:00"을 말한다(`draggingBellSeconds`). 아래 내용은 App Clip 과 역사로 남긴다.

종 노브를 끌면 그 지점을 **두 가지로** 읽어줍니다. 발표자는 "몇 분 남았나"와
"몇 분째 말하고 있나"를 둘 다 알아야 하기 때문입니다.

```
⚑ 1:00   ← 종료 전 남은 시간 (주황, DSColor.marker)
▶ 4:00   ← 시작 후 경과 (강조색)
```
(5분 발표에서 종료 1분 전에 종을 두면 위와 같이 나옵니다)

- **배지 두 줄의 색은 링에서 그 종의 양옆 구간 색을 그대로 씁니다**(`sectionColors(around:)`).
  링은 이미 알림 경계로 구간마다 색이 나뉘어 있어서, 종을 잡았다고 다른 색 체계(주황/강조색)로
  갈아타면 "지금 만지는 구간이 어디였더라"를 다시 찾게 됩니다. 배지 줄 색과 링 구간 색이 같아야
  어느 숫자가 어디인지 읽히므로, **한쪽만 바꾸지 마세요.**
- 드래그 중에는 링 경계도 손끝을 따라옵니다(`liveOffsets` — 저장은 손을 뗄 때 이뤄지므로,
  저장된 값만 보면 색 경계가 따라오지 않습니다).
- 종이 여러 개일 때 잡고 있는(또는 방금 놓은) 종만 100%, 나머지는 25%로 물러납니다.
  **종 노브(`alertKnobs`)와 작대기 마커(`ClockMarkers.dimmedIndices`) 둘 다** 흐려져야 합니다.
  하나만 흐려지면 따로 노는 것처럼 보입니다.
- 배지·링 강조·흐리기가 모두 `highlightedMarker`(클립은 `highlightedAlert`) 하나를 따라갑니다.
  드래그 중이면 손가락 위치, 놓은 뒤 **3초**(`tooltipLingerSeconds`) 동안은 확정된 위치입니다.
- 3초가 지나면 배지·링 강조·흐려진 종이 **한꺼번에 0.35초 디졸브**로 원래대로 돌아옵니다
  (`dissolveDuration`). 들어올 땐 0.2초로 빠르게, 나갈 땐 천천히 — `highlightAnimation` 이
  방향에 따라 두 값을 골라 씁니다. 사라지는 뷰에는 `.transition(.opacity)` 가 붙어 있어야
  뚝 끊기지 않습니다.
- 구현: `TimerMainView.markerDragTooltip` / `alertSplitArc`,
  `ClipClock.alertDragTooltip` / `alertSplitArc` — **두 곳을 함께 고쳐야 합니다.**
- **가운데 시간·버튼은 링 안쪽에 가둡니다**(`centerContentDiameter`). 두 줄일 때는 안쪽 줄
  안쪽이 한계라, 바깥 원 기준으로 글자 크기를 잡으면 "110:00" 이 링을 덮습니다. 시간 묶음이
  ZStack 의 마지막 자식이라 그 위에 그려지고, 그러면 **링 위의 종·핸들 터치까지 글자가 가로챕니다.**
- 배지가 3시·9시 방향에서 화면 밖으로 나가지 않도록 메인 앱은 x 오프셋을 화면 폭으로 자릅니다
  (`markerBadgeHalfWidth`). 배지 글꼴·여백을 키우면 이 어림값도 같이 올리세요.
- **배지는 언제나 최상단이어야 합니다.** 3시·9시 방향 종은 배지가 가운데 시간 글자와 같은
  높이에 오고, 안쪽으로 잘린 x 오프셋 때문에 실제로 겹칩니다. 두 겹으로 보장합니다:
  - `clockView` ZStack 안: 두 툴팁에 `.zIndex(2)` — 시간+버튼 묶음이 마지막 자식이라
    zIndex 없이는 배지를 덮습니다.
  - 바깥 `VStack`: `clockView` 에 `.zIndex(1)` — 배지가 원 밖으로 나가 아래쪽 템플릿 바·
    구간 리스트에 덮이지 않게.
  - 클립은 `ClipTimerView.clock(size:)` 에서 **가운데 시간을 `ClipClock` 보다 먼저** 둡니다.
    순서를 되돌리면 같은 문제가 재발합니다.

### 링 구간 색 (진행 중에도 유지)
알림으로 나뉜 링은 **타이머가 도는 동안에도 구간 색을 그대로 쓴다**(`showsAlertSectionColors`는
오버타임에서만 꺼진다). 시작하자마자 단색으로 바뀌면 "지금 몇 번째 구간인가"가 사라지는데,
발표 중에 가장 알고 싶은 게 그거다. 남은 호만 줄어들고 색 경계는 제자리에 있어서, 경계를 지날
때마다 색이 하나씩 없어진다.

- 구간 번호 역매핑은 **`TimerSections.ringSectionIndex`** 하나를 쓴다. 링은 "남은 시간" 좌표라
  경과 순서와 반대이고, **진행 중에는 지나간 경계가 호에서 빠져 조각 수가 줄어든다** —
  자리 번호(조각 수 − 1 − i)로 세면 그 순간 남은 구간의 색이 통째로 밀린다.
  "이 조각 끝보다 뒤에 있는 알림이 몇 개인가"로 세면 언제나 맞는다(테스트: `TimerSectionsTests`).
- 구간 **번호(1·2·3)** 는 대기 중에만 붙인다 — 진행 중에는 구간이 하나씩 사라지며 번호만 바뀌어
  어지럽다.

### 메인 화면 위계 (2.3.5)
⚠️ **걸고 끝날 때 원은 제자리다.** 대기 중에도 원 아래에 구간 카운트다운 몫의 높이를 보이지 않게 맡아 둔다(`reservesCountdownSpace`) — 안 그러면 원이 남는 높이의 가운데에 서 있다가 시작·끝마다 위아래로 뛰었다. 걸 때 링은 걸기 전 좌표(1° = 10초)에서 진행 중 좌표(설정 시간 = 한 바퀴)로 펼쳐진다(`unfoldDialOnStart`, 정지의 되감기를 거꾸로 돈다). 링 자체의 초 애니메이션은 그 순간 끈다(`transaction(value: isProgressMode)`) — 보간하면 휘감겼다. ⚠️ 멈추거나 끝나면 남은 호와 핸들·종이 링을 따라 설정 자리까지 되감긴다(`rewindDialOnStop`, 끝났으면 12시에서 차오르는 모습). ⚠️ 상태가 바뀐 그 화면은 아직 이전 좌표로 그린다(`drawnAsProgress`·`activeMorph`) — 장면은 `onChange` 뒤에 걸려서, 그 한 화면을 새 좌표로 그리면 종이 탁 튀었다가 돌아왔다. 진행 중 링(설정 시간 = 한 바퀴)과 걸기 전 링(1° = 10초)은 좌표가 달라서 남은 시간과 좌표를 함께 옮겨 그린다. 바로 바꾸면 호가 순간이동했고(시작 직후 정지하면 꽉 찬 원이 뚝 사라졌다), 비웠다가 다시 채우면 처음부터 다시 시작하는 것처럼 보였다. 링은 숫자와 같이 반올림한 남은 시간을 그린다(`ringRemaining`).
주인공은 원과 시작 버튼이다. 강한 색은 시작 버튼(테마 강조색) 하나다. 원 위는 비운다. 원 아래는 문장 한 줄과 버튼 자리 하나다(`DialAlertLine`). 문장은 끝나기 몇 분 전인지 말한다("종료 3분, 1분 전에 알려 줘요"). 시간만 나열하고 "종료 … 전"은 문장이 한 번 말한다(키 `Alerts you %@ before the end`). 시간 글자는 링의 그 종과 같은 색이다. **문장은 배지(캡슐 + ⇄)이고 누르면 기준이 바뀐다**(2026-12-23, `dialAlert.readsFromStart`, 기기에 남는다): "시작 7분, 9분 이후에 알려 줘요"(키 `Alerts you %@ after the start`, "시작"은 노랑). ⚠️ 두 기준을 두 줄로 나란히 세우지 말 것(2026-11-29 에 뺐다) — 같은 종 둘을 기준만 바꿔 한 번 더 말했고 링 위 종까지 세 번이었다. 한 번에 한 기준이다. ⚠️ 문장 바꾸기에 애니메이션을 걸지 말 것 — 링의 되풀이 애니메이션을 물려받아 글자가 겹친 채 남았다. 종을 끄는 동안에는 원 가운데가 두 기준을 함께 말한다(`draggingBellSeconds`). 알림 조작은 셋뿐: **링의 빈 자리를 두 번 눌러 더하기**(누른 각도가 그 시각, `TimerMainView.ringAddTarget`. 개수 한도 없음. ⚠️ `+ 알림 추가` 버튼은 2026-11-16 에 지웠다 — 되살리지 말 것). 더한 종은 **그 자리에서** 작은 점이 커지며 생긴다(`knobAnchor` — 바깥 틀이 원 한가운데라 기준점을 안 주면 가운데에서 날아온다), 종 끌기, 종을 **두 번 눌러** 지우기(되돌리기 4초. 한 번 탭으로 지우면 종을 잡으려다 스친 손가락에 알림이 사라진다). 지우는 길은 화면에 안 보여서, 한 번 지워 보기 전까지는 종을 더하거나 끌 때 "종을 두 번 누르면 지워집니다"를 4초 말한다(`DialAlertLine`, 백지 단계에서는 할 일 한 줄이 그 말로 바뀐다). 버튼 자리에는 더해 보기 전까지 "링을 두 번 누르면 알림이 생겨요"가 선다. 저장·초기화·불러오기는 🔖 시트(`TimerTemplateView`) 안이다.
**구간 목록**: 가운데 시간을 눌러 여는 시트(`TimeInputSheet`)의 둘째 칸에서 구간 길이를 위에서부터 적으면 총 시간과 경계 알림이 선다(`IntervalList`, 테스트 `IntervalListTests`). 구간을 따로 저장하지 않는다 — 저장되는 것은 총 시간과 알림이다(제보 2026-11-16). 칩 줄과 `TemplateQuickBar` 는 지웠다 — 되살리지 말 것.
종은 주황 하나가 아니라 **그 종이 끝내는 구간의 색**이다(`AlertPresets.bellSectionIndex`). 링 조각·종·문장의 시간 글자가 같은 색이라 어느 종이 어느 시간인지 읽힌다. 문장에서는 시간만 칠한다("전"은 그대로).
**어디부터 줄어드는지 걸기 전에 보인다.** 먼저 줄어들 구간(1구간)만 진하고 나머지는 40%, 핸들 앞에 줄어드는 방향의 ‹‹ 가 있다(`activeSectionIndex`, `firstShrinkHint`). 도는 동안에는 지금 구간이 진하다. 끄는 동안은 경계를 봐야 해서 전부 진하다.
**종을 끄는 동안 원 가운데는 천천히 바뀐다**(`bellReadoutVisible`, 0.4초). 놓으면 값을 0.6초 보여 준 뒤 돌아온다. 손을 떼는 자리는 애니메이션을 끄므로(아래 "다이얼 드래그") 화면을 `draggingMarkerOffset` 에 바로 묶으면 뚝 바뀐다. 종과 링 자체는 손가락을 바로 따라간다.
**시작하면 ‹‹ 가 호 끝을 따라 3초 보이다 사라진다**(`runningHintExpired`). 일시정지 뒤 재개에는 나오지 않는다.
**호 전체의 양 끝은 둥글다**(`RingEndCap`). 구간 경계는 맞붙는다. ⚠️ 구간 호에 `.round` 캡을 쓰면 옆 구간으로 부풀고, 원을 얹으면 흐린 구간에서 겹친 자리만 진해진다. 호 바깥쪽 반원만 그린다. 워치·첫 실행 그림도 끝이 둥글다.
⚠️ 하단 막대의 세션 모드는 **켜고 끄는 토글 버튼 하나**다(`Toggle` + `.toggleStyle(.button)`, 판정은 `modeBinding`). 두 칸 세그먼트(타이머 | 세션)로 되돌리지 말 것 — 막대의 유리 캡슐 안에서 세 겹으로 보였고, 탭 막대처럼 읽혀 화면이 둘인 앱 같았다.
종·핸들은 입체(`raisedKnob`)다. 빛은 언제나 위에서 오도록 역회전 안쪽에 건다.
세션 모드(세로)는 원 위 여백을 덜어 원을 올리고 0.86 배로만 줄인다. 켜고 끌 때·대본이 펼쳐질 때 원은 스프링으로 제 자리로 간다.
⚠️ 구간 번호와 아래의 구간 길이 칩은 일반 화면에 다시 세우지 말 것. 숫자 `1:00` 이 알림과 구간 길이 두 뜻으로 나왔다. `SectionLengthBar` 는 펼친 듀오 화면에서만 쓴다. 프리셋 안내 팁은 지웠다.

### 대기 중 화면 — 구간 길이를 걸기 전에 보여준다
⚠️ 이 절의 일반 화면 칩은 위 "메인 화면 위계"가 대체한다.
알림을 두 개 이상 켜 두면 원 아래에 **구간 길이 칩 한 줄**이 선다(`SectionLengthBar`) —
`○ 9:00  ○ 1:00` 처럼.

왜: 알림을 옮기는 조작은 링 위에서 **각도**로 한다. 각도는 "몇 분짜리 구간이 생겼나"를 말해
주지 못해서, 종을 옮겨 놓고 나서야 "그래서 첫 구간이 몇 분이지?"를 머리로 계산하게 된다.
그 답을 숫자로 바로 아래에 둔다.

- 색은 `SectionPalette` 그대로 — 링의 그 구간 호와 **같은 색**이어야 "저 파란 조각이 이 9:00"
  이라는 연결이 산다. 점 모양(빈 원)도 `SectionCountdownList` 의 '아직 오지 않은 구간'과 맞춘다.
- **실행 중에는 서지 않는다** — 그 자리는 줄어드는 숫자(`SectionCountdownList`) 몫이다.
  둘을 같이 세우면 같은 구간을 두 번 그리는 셈이고, 도는 동안 알고 싶은 건 남은 시간이다.
- 다 들어가면 **가운데**, 넘치면 가로로 민다(`ViewThatFits`). ⚠️ 스크롤뷰만 쓰면 칩이 늘 왼쪽에
  붙는데 바로 위의 원은 가운데라 어긋나 보인다.

### 타이머가 끝나면 — 화면을 덮지 않는다
`TimerAlertView` 는 아래에서 올라오는 빨간 버튼 하나다("시간이 다 됐어요 · 확인"). ⚠️ 전체 화면 알림으로 되돌리지 말 것 — 발표·수업 중에 보던 대본·구간이 사라지고 청중에게도 크게 보였다.

### 실행 중 화면 — 링 한 겹 + 원 아래 구간 카운트다운
실행 중에도 화면은 **원 하나**다. 링은 알림 경계로 나뉜 구간 색을 그대로 유지하고
(`showsAlertSectionColors`), 가운데는 **전체 남은 시간 한 줄**, 그 아래에 동작 버튼 두 개,
원 밖 아래에 **구간별 카운트다운 리스트**(`SectionCountdownList`)가 선다.

⚠️ **2.2.0 에서 넣었던 "타이머 모양 선택"(원형 링 / 이중 링 / 구간 막대 / 접은 줄)과
이중 링·원 밖 버튼 바·선형 막대는 그 직후 전부 걷어냈다 — 모양 선택 자체를 없앴다.**
같은 시간을 두 군데에 그리면(원 두 겹, 또는 원 + 막대) 볼 때마다 어느 쪽이 무엇인지
골라야 해서 오히려 느리다.
`TimerShape`·`TimerActionBar`·`SectionProgressBar`·`SectionBarLayout`·`SnakeTimerView`·
`TimerShapeSilhouette`·`TotalTimelineStrip` 은 삭제됐다 — **되살리지 말 것.**

- **대기 중 시작 버튼은 넓은 알약이다**(2026-11-16, `TimerButtonStyle.width`). 폭은 도는 동안 버튼 둘이 쓰는 폭(`buttonRowWidth` = 버튼 × 2.5)과
  같아서 걸고 끝낼 때 버튼 줄의 자리가 그대로다. 걸면 알약이 오른쪽 원(일시정지)으로 줄고 정지가 왼쪽에 선다.
  ⚠️ 오른쪽 버튼은 **버튼 하나**가 모양·심볼을 바꾼다(`rightButton`). 상태마다 다른 버튼으로 갈아 끼우면 전환이 뚝 끊긴다.
  **길게 누르면 저장한 설정을 골라 바로 건다**(`startMenu`, 대기 중에만, 최대 6개, 순서 `QuickStartPublisher.ordered`). ⚠️ 🔖 시트와 같은 길(`apply(template:)`)이고,
  숨은 손짓이라 여기에만 있는 기능은 두지 않는다. `contextMenu` 는 조건으로 붙였다 떼지 말 것(버튼이 새로 만들어져 전환이 끊긴다). 지표: `start_menu_used`.
  **걸면**: 재생 알약이 그 자리에서 오른쪽 원으로 줄어든 뒤 일시정지로 바뀌고(`launchArmed`, 줄어드는 동안은 아직 파란 ▶), 왼쪽에 정지가 자라난다.
  ⚠️ 재생 원을 링의 시작점으로 날려 보내는 연출은 넣었다가 뺐다(2026-11-16) — 되살리지 말 것.
  **도는 동안 버튼은 4초 보이다 물러나고 시간이 원 한가운데에서 커진다**(`controlsHidden`, `bigTimeScale`, 링 안쪽 지름의 86% 까지). 화면을 누르면 시간이 작아지며 버튼이 돌아오고, 나와 있을 때 다시 누르면 바로 숨는다(`toggleControls`).
  자리(레이아웃)는 그대로 두고 배율·위치·투명도만 바꾼다(치우면 가운데가 흔들린다).
  ⚠️ 물러나는 것은 `running` 뿐이다(일시정지·오버타임·끝남은 버튼을 눌러야 풀린다). 물러난 버튼은 눌리지 않아 첫 탭은 꺼내기만 한다. VoiceOver·스위치 제어에서는 물러나지 않는다.
  스크린샷 장면에서는 물러나지 않는다(확인할 때 `-screenshotHidesControls YES`). **정지는 언제나 빨강 ■**(`stop.fill`, `DSColor.negative`)이고 워치·잠금화면도 같다.
  걸고 멈출 때 햅틱(`timerActionFeedback`, 끝나서 바뀔 때는 울리지 않는다), 스페이스 = 시작·일시정지·재개. 글자 라벨은 달지 않는다(25개 언어 폭이 제각각이다).
- **버튼은 원 안에 있다**(`TimerButtonStyle`, `buttonRow`) — 가운데 시간 바로 아래.
  원 밖으로 뺐던 이유는 가운데를 두 줄(전체 + 구간)로 쓰려던 것인데, 그 두 줄이 없어졌으므로
  버튼이 다시 안으로 들어왔다. 정지는 빨간 원 ■(`DSColor.negative`, 대기 중에는 없다 — 워치·잠금화면도 같다),
  시작·재개는 `DSColor.positive`, 일시정지는 `DSColor.negativeSoft`(주황).
- **가운데는 전체 남은 시간 한 줄뿐이다.** "지금 구간이 얼마 남았나"는 원 아래 리스트가 답한다.
- **SectionCountdownList** (`Rereminder/Views/Components/SectionCountdownList.swift`):
  45분을 20+25로 나눴다면 앞의 20:00 만 줄고 25:00 은 제자리에 서 있다가 경계를 지나면
  줄기 시작한다. 색은 링의 구간 색(`SectionPalette`)과 같고 **지금 구간만 100%**.
  남은 시간 계산은 `TimerSections.remainingSeconds` 하나만 쓴다.
  알림이 하나뿐이라 구간이 하나면 대신 `nextAlertInfo` 한 줄이 선다(둘 다 두면 같은 말이 두 번).
- ⚠️ **`SectionInnerRing`(원형 이중 링)은 삭제됐다 — 되살리지 말 것.** iPhone 은 링 한 겹 +
  원 아래 리스트로, 워치는 둥근 사각 링(`RoundedRectRing`)으로 옮기며 마지막 사용처가 없어졌다.

### 첫 실행 — 하얀 화면과 그림 한 번 (BlankStart)
`Rereminder/Modules/BlankStart.swift` + `Views/Onboarding/BlankStartIntro.swift`. 옛 다섯 장 온보딩(`OnboardingFlowView`·`OnboardingUseCase`)은 지웠다.
단계·패턴 제안·무료 문턱·말 걸기를 한 장에 모은 그림은 `docs/product/EXPERIENCE_EVOLUTION.md` — 숫자를 바꾸면 함께 고칠 것.

- 그림은 **무엇에 쓸 타이머인지 먼저 묻는다**(발표·수업·회의·운동·공부·직접 적기). 고른 말이 그림 속 타이머의 이름표가 된다 — 그냥 시계가 돌면 무슨 그림인지 모른다.
  ⚠️ 그 말을 문장에 끼워 넣지 말 것(조사·격·관사가 언어마다 틀어진다). 이름표로 따로 세운다.
- 그림 순서: 끝에서만 울리는 타이머 → "울리면 이미 시간 관리에 실패한 거예요" → "그 전에 알려 주는 예비 알림이 필요해요" → 15분에 5분 전·1분 전이 울리며 그때 할 일을 말한다.
- ⚠️ **알림이 있는 체험은 한 배속으로 줄이지 않는다**(`OnboardingDemoTimer.Pacing.slowNearAlerts`, `warpSpeed`). 빈 구간만 빨리 감고 종과 종료 앞 2.5초·뒤 1.5초는 실제 속도다. 쭉 줄이면 종이 숫자에 묻혀 정신없다. 해 보기도 같다.
- ⚠️ 울릴 때 뜨는 주황 배너는 링과 틈을 둔다(`DemoStage.bannerSpace`). 링의 선과 12시의 종이 틀 밖으로 나와, 딱 맞추면 얹혀 보인다.
- ⚠️ 그림·해 보기·수업 틀(`LessonShell`)은 **가로로 눕힌 아이폰**(`verticalSizeClass == .compact`)에서 글과 버튼을 왼쪽, 원을 오른쪽에 둔다. 위아래로 쌓으면 원이 화면 밖으로 나간다. 새 수업 화면도 `LessonShell` 을 쓸 것.
- 다시 보기: 설정 ▸ 도움말 ▸ **첫 안내 다시 보기**(`IntroReplayView`, 그림 → 해 보기. 고른 자리를 다이얼에 올리지 않는다). 활용법 안쪽(`GuideBookView`)에도 따로 있다.
- 흐름: 그림(`BlankStartIntro`, 30초쯤) → 해 보기(`BlankStartPractice`, 종을 옮기고 시작을 눌러 빠르게 본 뒤, **링을 두 번 눌러 종을 더하고**, **종을 두 번 눌러 지워 본다**(전부 지워도 된다. 다 지우면 빈 다이얼로 들어간다). 두 손짓 모두 화면에 안 보여서 여기서 한 번씩 해 보게 한다. 남은 종이 진짜 다이얼에 올라간다) → 앱. 덮개라 뒤 화면이 비치지 않는다.
- ⚠️ **해 보기의 단계는 안내 문장만 바꾼다**(2026-12-08). 종 끌기와 시작 버튼은 보는 동안만 빼고 언제나 되고, 더하기·지우기는 해 보지 않아도 "다음"이 있다. 링을 두 번 눌렀는데 더할 수 없는 자리면 원이 고개를 젓는다(`HeadShake`). 단계마다 한 손짓만 받던 시절에 "시작을 눌러도 종을 바꿔도 아무 일도 없는 모형 같다"는 제보가 왔다 — 손짓을 단계로 잠그지 말 것. 의견 요청 알림창은 첫 실행을 끝내기 전에는 뜨지 않는다.
- 단계(`BlankStart.Stage`, 완주 횟수): 0 다이얼·설정·할 일 한 줄 → 1 알림 문장(두 번 눌러 더하기) → 2 저장 수업 → 3 세션 전환 → 5 전부(기기 칩·기기 질문·팁). ⚠️ 🔖 는 단계와 무관하게 처음부터 보인다 — 숨겼더니 "설정을 저장해 시작하고 싶은데 길이 없다"가 됐고 위젯은 앱에서 저장하라고 말했다. 백지 단계에서 종을 지웠거나 하나도 없으면 문장 줄(되돌리기·더하기 안내)을 세운다. 시드 템플릿은 심지 않는다. 설정 첫 화면 요금제 바로 아래의 **모든 기능 보기**로 언제든 전부 연다(예전엔 화면 모드 섹션 안이라 기존 사용자가 못 찾았다)(세션 모드가 당장 필요한 발표자의 길이다).
- 기능 수업(`FeatureLessonView`): 직접 눌러 보는 장난감이다. 확인할 때는 DEBUG 빌드에 `-screenshotLesson session`(moreAlerts·templates·overtime)을 주면 바로 열린다. 세션 수업은 다음에 누를 구간 줄의 테두리가 숨 쉰다 — 무엇을 눌러야 하는지 몰랐다. 새로 설치한 사람에게 완주 뒤 하나씩(`dueLesson`: 1 알림 더하기 · 2 저장 · 4 오버타임, 양보해서 놓치면 다음 완주에). 세션 모드는 첫 진입에 배우고, 3회째에는 토스트로 자리만 알린다. 설정 ▸ 이 앱 활용법 보기(`GuideBookView`)에서 언제든 다시 본다.
- **빈 원이 차오른다**(`dialFillAngle`, `DialFillMask`): 12시에서 핸들까지 차며 지나는 자리에 종이 나타나고, 도착하면 햅틱 뒤 1구간 강조와 ‹‹ 로 이어진다. 줄어드는 길을 거꾸로 먼저 보여 준다. 첫 시작 전에는 열 때마다, 이미 쓰던 사람에게는 한 번(`shouldPlayDialFill`). 손이 닿거나 시작하면 바로 끝난 모습이 된다. 동작 줄이기면 재생하지 않는다. ⚠️ 호마다 `trim` 을 움직이면 구간이 동시에 자란다. 가림막 하나를 움직일 것. ⚠️ 앱을 열 때 뜨는 안내가 닫힌 뒤에 재생한다(`holdsDialFill`).
- **기존 사용자에게는 묻는다**: 기능은 그대로 전부 보이고, 업데이트 뒤 첫 완주를 닫을 때 "너무 복잡하지 않나요?"를 한 번 묻는다(`shouldAskComplexity`). 단순하게 고르면 저장까지 보이고, 세션 모드를 써 본 사람은 세션 전환도 남는다. 지표: `complexity_answered:{simpler|fine}`.
- 새로 설치한 사람의 칩은 자기가 저장한 것만이다. 시작할 때 저절로 저장하지 않고, 기록에 임시 설정을 물리지도 않는다(`TimerViewModel.saveTimerRecord`, 물리면 함께 삽입되어 칩이 된다). 기존 사용자는 그대로다.
- ⚠️ 수업 화면이 떠 있을 때 `popoverTip` 을 띄우면 그 위에 겹쳐 터치를 막는다 — `tipsAllowed` 로 막는다.
- ⚠️ **기존 사용자의 기능은 줄지 않는다.** `isNewInstall` 은 온보딩을 본 적 없고 타이머를 건 적도 없을 때만 참이고 한 번 정하면 바뀌지 않는다. 드러난 것을 감추는 것은 사람이 고른 때뿐이다.
- ⚠️ `isNewInstall` 은 실행당 한 번 정한다(`static let`). 화면을 그리는 중에 읽으므로 거기서 UserDefaults 에 쓰면 `@AppStorage` 가 다시 그리기를 불러 앱이 흰 화면으로 멈춘다(실행 인자로 문자열을 넘겼을 때 실제로 그랬다). 시험할 때는 `-blankStart.isNewInstall '<true/>'` 처럼 타입을 준다.
- ⚠️ 체험 원은 단계가 바뀌어도 자리와 크기가 그대로다. 위에서부터 고정하고, 나중에 생기는 버튼은 자리를 미리 비워 둔다. 본 화면의 원은 크기를 값으로 넘기지 말고 통째로 `scaleEffect` 한다(`TimerMainView`).
- ⚠️ 화면이 멈추거나 바뀌는 자리에는 버튼을 둔다. 사람이 눌러야 넘어간다(그림의 장면 사이, 해 보기의 종 옮기기 뒤). 데모 종은 위치만 링을 따르고 심볼은 똑바로 선다.
- ⚠️ 알림 권한은 그림이 끝난 뒤에 묻는다(`finishIntro`). 그림 위에 시스템 창을 띄우지 말 것.
- 체험 타이머(`OnboardingDemoTimer`)는 진짜 타이머가 아니다. 시뮬레이터를 다시 깔아도 iCloud 동기화로 돌던 타이머가 되살아날 수 있으니 확인할 때 헷갈리지 말 것.

### 2026-12-21 에 바뀐 것 (위 절들보다 이쪽이 맞다)
- **"어디에 쓰나요"는 해 보기 뒤에 묻는다**(`Views/Onboarding/OccasionQuestion.swift`, `BlankStart.Occasion`). 그림 앞에서 묻지 말 것 — 아직 아무것도 못 본 사람이다.
  답에 따라 하나가 열린다: 발표·수업·회의 → 세션 모드가 아래 막대에 바로(`opensSessionEarly`), 운동 → 1:00 + 0:30 × 8, 공부 → 뽀모도로가 다이얼에 올라간다(`loadRounds`, 해 보기에서 고른 종을 덮는다).
  건너뛸 수 있고, 다시 보기(`IntroReplayView`)에는 없다. 지표 `occasion_picked:<답>`. 확인: DEBUG `-introQuestion YES`. 시험 `testOccasionQuestionComesAfterIntro`.
- **해 보기의 종은 끄는 동안 1초 단위로 따라오고 놓을 때 10초에 붙는다.** 60초 단위로 옮기면 10분 원에서 36° 씩 뛰어 뚝딱거렸다.
- **종료 종**(`Views/Components/FinishBell.swift`): 도는 동안 12시에 마지막 구간 색 종이 선다(끝에 울린다는 표시, 옮길 수 없다). 누르면 그 자리에서 "끝나면 알람으로 울리기"(AlarmKit, 설정과 같은 키)를 켠다.
  도는 중에 바꾸면 `TimerEngine.refreshFinishDelivery()` 가 알림을 다시 깐다. 맥·visionOS 는 표시만.
- **원의 짧은 한 바퀴는 15분이 기본이고 설정 ▸ 화면에서 고른다**(5·10·15·20·30분, `TimeMapper.shortLapSeconds`, 키 `dial.shortLapSeconds`). 위 "원의 한 바퀴 길이" 절의 10분은 이 값으로 읽을 것.
- **저장한 설정 줄**(`TimerTemplateView.templateRow`): 큰 링 + 시간 + 종마다 구간 색 칩 + 반복·구간 이름·쓴 횟수. ⚠️ 시트 본문을 `Group` 으로 묶지 말 것(도구 막대 버튼이 둘이 됐다).
- **타이머를 링크로 보내기**(`Modules/TimerShareLink.swift`): 🔖 시트 오른쪽 위(지금 다이얼) · 줄을 길게 눌러(저장한 설정). 주소는 초대 페이지 + `?minutes=&seconds=&alerts=`, 읽는 쪽은 `ClipTimerViewModel.handle`.
  ⚠️ `minutes` 는 이미 나간 클립이 읽는 이름이라 빼지 말 것. 새 클립이 나가기 전에는 받은 쪽이 시간(분)만 맞고 알림 자리는 자동 배분이다. 클립은 120분까지, 반복·구간 이름은 못 싣는다.
  ⚠️ 본 앱이 깔린 사람이 링크를 열면 클립이 아니라 초대 페이지다(본 앱은 이 주소를 받지 않는다). 시험 `TimerShareLinkTests`.
- **기기 안내 화면에 앱 링크**(`DeviceConnectionHelpView.linkSection`): 복사 · 공유. 맥·워치 앱은 같은 App Store 페이지다.
- **쓰임새 모드**(2026-12-22, `BlankStart.Occasion` + `OccasionModeSection`): 설정 ▸ "어디에 쓰나요"에서 타이머(고르지 않음)·발표·수업·회의·운동·공부를 고른다. 첫 실행 질문과 같은 값(`blankStart.occasion`)이고 고르는 길은 `Occasion.select` 하나다.
  - **키 컬러**가 바뀐다: 타이머 파랑 · 발표 인디고 · 수업 보라 · 회의 청록 · 운동 로즈 · 공부 초록(`themeID`). 그 뒤 설정 ▸ 테마에서 고른 색은 다음에 모드를 바꿀 때까지 이긴다.
  - **링의 첫 구간이 키 컬러다**(`SectionPalette.start`): 키 컬러가 팔레트 여섯 색 중 하나면 거기서부터 돈다. 앱 그룹의 강조색(`theme.accentHex`)을 읽으므로 위젯·잠금화면·조명(`HomeLightPlan`)도 함께 따른다. 워치는 앱 그룹이 달라 파랑부터다.
    ⚠️ 모드 색은 팔레트에 있는 색만 쓸 것. 팔레트에 없는 테마(빨강·주황·노랑·모노)는 예전처럼 파랑부터다.
  - **쓰임새마다 그 자리만의 것이 하나 있고, 아래 막대 토글이 그것을 연다**(`Occasion.barToggle` · `toggleSymbol`, `Views/OccasionFeatures.swift`):
    - 발표: 대본(세션 모드, `scroll`).
    - 수업: **큰 시계**(`BigClockView`, `tv`) — 시간만 화면 가득, 도는 동안 바탕이 지금 구간 색. 세션 모드 토글은 옆 칸에 함께 선다(강사는 구간 이름을 쓴다).
    - 회의: **안건 나누기**(`list.number`) — 지금 시간을 안건 수로 똑같이 나눠 경계마다 종. 안건 수(2~6)는 설정의 회의 줄 아래에서 고른다. 끄면 켜기 전의 종으로.
      옆 칸의 **안건 시트**(`MeetingAgendaSheet`, `checklist`): 안건 이름(구간 이름과 같은 값 `sectionNames`), 도는 동안 **다음**으로 넘기면 안건마다 잡은 시간 → 쓴 시간과 차이가 남는다(`MeetingLog`).
      ⚠️ 타이머와 종은 계획대로 흐른다 — "다음"은 기록만 한다. 기록은 화면에만 있고 앱을 끄면 사라진다(다음 회의를 걸면 새로 시작).
    - 운동: **인터벌** 1:00 + 0:30 × 8(`repeat`) + 도는 동안 화면이 지금 구간 색으로 물들고 구간이 바뀌면 진동(`WorkoutPulse`, 운동으로 들어갈 때 세게)과 구간마다 다른 소리(`WorkoutSound`, 앱이 앞에 있을 때 · 진동 모드에서는 없음).
    - 공부: **뽀모도로**(`brain.head.profile`) + 오늘 마친 수가 원 위에 쌓인다(`StudyTally`, 끝까지 마친 회만, 날이 바뀌면 0).
    반복 토글(운동 · 공부)은 끄면 기본 설정으로 돌아간다. 도는 중에는 안 바뀐다. 고르지 않은 사람은 예전 그대로 세션 모드가 단계에 따라 선다.
    ⚠️ 회의 · 운동 · 공부를 고른 사람에게는 세션 모드 토글이 없다(발표 · 수업으로 바꾸면 선다). 세션 모드에 들어가 있는 동안에는 나올 길로 세션 토글이 선다.
    ⚠️ 아래 막대의 버튼에는 `contextMenu` 가 뜨지 않는다(길게 누르기로 고르는 길을 만들지 말 것).
    ⚠️ 링 계획(`TimerDialRings.Plan`)에 `paletteStart` 가 있어야 키 컬러가 바뀔 때 링을 다시 그린다.
  - 모드를 바꾸면 설정이 닫히고 메인으로 돌아간다(바뀐 색과 토글은 다이얼에서 보인다). 같은 모드를 다시 누르면 아무 일도 없다.
  - 설정에서 모드만 바꿔서는 다이얼을 건드리지 않는다. 시험 `testOccasionModeChangesTheBarToggle`.
- **설정 첫 화면 순서**: 요금제 → 모든 기능 보기 → 쓰임새 → 알림 → 화면(모드·테마·원 기준) → 기록·내 기기 → 단축어·백업·데이터 → 도움말(안내·활용법·문제) → 의견 보내기·보낸 의견·친구에게 소개 → 더 보기 → 버전. 한 칸에는 한 가지만.

### 화면 모드 — 기본값은 기기 설정을 따른다
`ThemeManager.appearanceMode` 의 기본값은 `system` 이다(고른 적 없는 설치). 예전에는 `"dark"` 고정이라 기기를 라이트로 쓰는 사람에게도 배경이 언제나 검정이었다.
설정 ▸ 화면 모드에서 고른 값은 그대로다. ⚠️ 새 화면은 `Color(.systemBackground)` 같은 시스템 색을 쓸 것. 검정·흰색을 박으면 한쪽 모드에서 깨진다.

### 설정 — 첫 화면에는 자주 쓰는 것만
`NoticeSettingView`: 요금제 → 알림 → 화면 모드 → 기록·기기 → 도움 → 버전. 나머지는 한 겹 안쪽 `alertsPage`(알림 설정)·`devicesPage`(내 기기)·`morePage`(더 보기).
⚠️ 의견 보내기는 첫 화면에 둔다. 코드 사용·잃어버린 Pro·빠른 테스트는 더 보기에 있다. 경로를 바꾸면 지원 페이지의 메뉴 경로도 고칠 것.

`TroubleshootingView`(설정 ▸ 도움말 ▸ 문제가 있나요?): 증상을 고르면 해 볼 일이 나온다. 안내가 실제 동작과 어긋나지 않게 고칠 때 함께 볼 것.

### 저장된 이름은 그대로 내보내지 않는다
`Timer.displayName(stored:)`: 앱이 만든 이름("Main 10 min / Pre-alert …", 옛 "메인 10분 / 예비 …")은 값이 달라도 알아보고 실제 값을 지금 언어로 쓴다(`TimerDisplayNameTests`).
⚠️ 토스트에 `showToast?("Start")` 처럼 리터럴을 넘기지 말 것 — `String` 은 번역되지 않는다. `String(localized:)` 로.

### 알림 문구는 알림을 켜는 자리에서 쓴다
⚠️ **알림 시트(`PrealertSettingsView`)는 삭제됐다(2026-09-06).** 어느 화면에서도 열리지 않는
죽은 파일이었다 — 이 문서만 살아 있는 기능처럼 적고 있었다. 지금 문구를 고치는 곳은
설정 > Messages(`NotificationMessageSettingView`) **하나뿐이다.**

⚠️ 원래 의도는 **문구가 필요하다고 느끼는 순간은 알림을 켤 때**라는 것이었다. 설정 깊숙한 곳
한 군데만 남은 지금은 그 자리를 아무도 찾지 못한다 — 되살린다면 알림을 켜는 자리에 붙일 것.

- 두 화면은 같은 값(`prealertMessages` / `finishMessage`)을 본다. 한쪽만 고치지 말 것.
- 빈칸의 placeholder 는 **실제로 나갈 기본 문구**여야 한다(`Timer.getPrealertMessage` 와 같은 말).
- ⚠️ 발표 모드로 시작하면 구간 이름으로 문구가 자동 생성돼(`"도입 complete"`) **사용자가 쓴
  문구를 덮어쓴다**(`applyPresentationSections`). 설정 화면에 그 사실을 적어 두었다.

### 발표 구간 대본 (구간마다 말할 것)
구간에 **대본·메모**를 적어 두면 발표 중 그 구간 차례에 원 아래에 펴진다.

- 저장은 이름과 같은 방식 — `TimerScreenViewModel.sectionScripts[구간 번호]`.
  ⚠️ 이름·대본은 고치는 즉시 기기에 남고(`rereminder.sectionText.v1`) 실행할 때 되살린다. 🔖 로 저장하면 템플릿 `sectionsData` 에 실리고, 불러오면 돌아온다.
  예전에는 메모리에만 있어 "대본이 저장 안 된다"는 제보가 났다.
- **빈 줄이 장표 경계다**(`ScriptSlides`, 2026-11-16 시험 중). 도는 동안 지금 장표 한 장만 보이고 머리에 `2 / 4`. 글 분량에 비례해 저절로 넘어가고, 누르거나 왼쪽으로 밀면 다음·오른쪽은 이전. 손으로 넘긴 장표는 시간이 따라잡을 때까지 붙잡는다(`ManualSlide`). 장표마다 시간을 적는 방식은 피드백을 듣고 정한다.
- 대본은 **구간 시간에 맞춰 저절로 흐른다**(`PresentationScriptPanel.follow`) — 구간을 절반 썼으면 글도 절반, 끝 10% 는 마지막 줄에 머문다. 속도 설정은 두지 않는다. 손으로 밀면 3초 쉬었다 다시 따라간다.
- 도는 동안 대본은 **프롬프터로 읽는다** — 글씨는 `.title` 굵게(`PresentationScriptPanel`). 세션 모드 심볼은 `scroll`(두루마리, 대본으로 읽힌다).
  구간은 알림 경계에서 파생되므로 **글도 번호를 따라간다**(알림을 옮겨 구간이 줄면 그 번호의
  글은 화면에서 사라진다. 지워지지는 않는다).
- 시작할 때 `syncSectionsFromAlerts()` 가 `PresentationSection.script` 로 실어 보내고,
  템플릿으로 저장하면 `sectionsData` 에 함께 들어간다. **`script` 에 기본값이 있어야**
  대본이 없던 시절 템플릿도 그대로 열린다.
- 적는 곳: 구간 카드 **오른쪽의 심볼 버튼**(비었으면 연필, 적었으면 구간 색 말풍선) → `SectionScriptSheet`(시트). 카드마다 "대본 적기" 글자 줄을 다시 세우지 말 것 — 안 쓰는 사람의 목록이 그 말로 찼다. 적어 둔 대본만 미리보기 줄로 보인다. 구간의 시간 범위는 링과 같은 구간 색이다. 카드 안에 여러 줄 입력을 넣으면
  목록이 키보드마다 출렁인다.
- 구간 이름은 글자마다 저장된다. 고치는 동안 카드 오른쪽 ✓ 가 마치는 버튼이고, 마치면 초록 ✓ 가 1.5초 남는다. ⚠️ 키보드 위 "Done" 막대는 눌러도 닫히지 않아 지웠다 — 되살리지 말 것.
- ⚠️ **구간 이름을 적는 동안에는 원을 그리지 않는다**(`TimerMainView` 의 `isEditingSectionName`). 키보드가 화면 절반을 먹어, 원을 줄여 남겨 두면 정작 고치는 카드가 두세 장밖에 안 보였다. 목록이 화면을 다 쓴다.
- 보는 곳: `PresentationScriptPanel` — **발표가 도는 동안** 구간 목록 대신 선다(목록은 고칠 때
  필요한 것이고, 도는 동안에는 읽을 것만 남는다). 대본이 비어 있으면 목록이 그대로 선다.
- ⚠️ 발표 화면은 **`TimerMainView` 하나뿐**이다(앱은 `TimerUnifiedView` → `TimerMainView` 로 돈다).
  예전에 있던 `PresentationDisplayView`·`PresentationSetupView`·`PresentationContainerView` 는
  어디에서도 열리지 않는 죽은 화면이라 2.2.0 에서 지웠다 — 발표 화면을 새로 만들지 말고 여기를 고칠 것.

### 다이얼 드래그 (튐 방지)
흰 핸들·종 노브 모두 **손가락 각도만 이어 붙이고, 자르는 건 화면에 그릴 때 한 번만** 합니다.

⚠️ **이 산술은 `Shared/Modules/DialDragTracker.swift` 한 곳에만 있습니다.**
메인 앱(`TimerMainView` 흰 핸들·종 노브)과 App Clip(`ClipClock` 둘)이 **같은 것**을 씁니다 —
예전에는 같은 모양이 네 벌 복사돼 있어서, 한 곳만 고쳐 놓고 고쳤다고 믿기 쉬웠습니다.
새로 다이얼을 만들 때도 직접 계산하지 말고 이걸 쓰세요. 테스트: `DialDragTrackerTests` (8개)

- `TimeMapper.ringAngle(at:center:)` — 고정 좌표계 좌표 → 링 각도(12시 = 0°, 시계 방향)
- `TimeMapper.unwrappedAngle(_:continuing:)` — 359° → 1° 를 +2° 로 이어 붙임 (두 바퀴째까지)
- 잡은 순간 `value.startLocation` 으로 **손가락과 노브의 각도 차(grab delta)** 를 기억합니다.
  이게 없으면 노브를 집는 순간 손끝으로 순간이동합니다(히트 영역이 지름 2.8 × 선 두께라 최대 13° ≈ 130초).
- 각도는 회전에 휘둘리지 않게 **이름 붙인 고정 좌표계**에서 읽습니다
  (`rereminder.dial` / `rereminder.alerts` / 클립 `clip.dial`).
  좌표계를 얹은 뷰에 `.frame(width: size, height: size)` 가 있어야 중심이 `size/2` 로 확정됩니다.
  클립은 히트 여백까지 포함한 프레임이라 중심이 `size/2 + hitMargin` 입니다(`dialCenter`).
- **`TimeMapper.angleDelta` 를 다시 쓰지 마세요.** "지금 표시 중인(=잘린) 각도"를 기준 삼기 때문에,
  손가락이 허용 범위를 크게 벗어나면 최단 방향이 뒤집혀 반대편으로 순간이동합니다.
  (종을 총 시간 너머로 계속 끌면 0 으로 / 흰 핸들을 0 아래로 끌면 30분으로 튀던 문제)
- 드래그 중에는 `withAnimation` 을 걸지 않습니다. 손가락보다 늦게 따라와 미끄러지는 느낌이 납니다.
  10초 단위 스냅은 손을 뗄 때(`onEnded` / `angleToSeconds`)만 합니다.
- **손을 뗄 때도 애니메이션을 걸지 않습니다** (`Transaction.disablesAnimations`).
  종 목록의 `ForEach` id 가 **알림 초**라서, 옮긴 값을 지웠다 다시 넣는 순간 SwiftUI 는
  "다른 종이 사라지고 새 종이 나타났다"고 보고 `.transition(.scale + .opacity)` 를 재생합니다 —
  종이 펑 튀어 보이던 정체입니다. 링 밖으로 끌어 **지우는** 경우만 그대로 페이드아웃시킵니다.
- 종 크기도 `isDraggingThis` 가 아니라 **`isFocused`**(배지가 남아 있는 동안) 를 따릅니다.
  손 떼는 순간 2.0 → 1.6 으로 줄면 그것도 튀어 보입니다. 배지가 녹을 때 같이 작아집니다.
- **종과 흰 핸들이 겹치면 방향으로 가릅니다.** 30초 타이머 + 20초 알림은 둘이 1° 차이라 위에 있는 종이 터치를 가져갑니다. 종이 한계까지 왔는데 시계 방향으로 더 끌면 핸들로 넘어갑니다(`shouldHandOffToDial`). 반시계 방향은 종입니다.
- **종을 지울 때도 페이드가 없습니다.** 0 자리에 들어오면 놓기 전에 미리 흐려지고(`willRemove`), 놓는 순간 바로 없어집니다. 천천히 녹이면 링은 이미 합쳐졌는데 종만 남아 지워졌는지 헷갈립니다.
- 메인 앱(`TimerMainView.alertKnobs`)과 App Clip(`ClipClock.alertKnobs`) **둘 다 같은 규칙**입니다.

### 원의 한 바퀴 길이 — 총 시간을 따라간다 (2026-12-08)
`TimeMapper.lapSeconds(fitting:)` + `TimerScreenViewModel.dialLapSeconds`. 제보: "5분이나 10분을 설정할 때 원이 1시간인 게 불편하다."
한 바퀴가 늘 60분이면 10분 + 3분·1분 전 알림이 60° 안에 몰려 종끼리 겹쳤다(아이패드 스크린샷).

- 총 시간이 **10분 이하면 한 바퀴가 10분**, 넘으면 60분(60분 초과는 예전처럼 안쪽 줄). 8분 → 10분 원, 45분 → 60분 원.
  기본 설정(10분)은 꽉 찬 한 바퀴이고 핸들이 12시에 선다. 스냅은 어느 원에서든 10초다(10분 원에서는 6°).
- ⚠️ **끄는 동안에는 한 바퀴 길이를 바꾸지 않는다**(`beginDialDrag` 가 붙잡고 `endDialDrag` 가 놓는다). 손가락 밑에서 좌표가 바뀌면 핸들이 튄다.
  10분 원에서 한 바퀴를 넘겨 끌면 안쪽 줄로 20분까지 가고, 놓으면 60분 원으로 옮겨 간다. 60분 원에서 10분 아래로 줄여 놓으면 10분 원이 된다.
- 옮겨 가는 장면은 시작·정지와 같은 장치다(`refitDialLap` → `DialRewind`, 바뀐 그 화면은 `drawnLapSeconds` 로 아직 이전 원을 그린다). 시트·저장한 설정으로 바뀌어도 같다.
- 끄는 동안 핸들은 스냅된 값이 아니라 손끝 각도를 그린다(`liveDialAngle`). 10분 원은 10초가 6° 라 스냅 값만 그리면 뚝뚝 끊긴다.
- ⚠️ 걸기 전 링의 좌표를 쓰는 곳은 `TimerMainView.dialLap` · `idleAngle(ofSeconds:)` · `idleLapsPerSecond` 를 쓸 것. `TimeMapper` 의 한 바퀴 길이를 받지 않는 함수(`secondsToAngle(from:)` 등)는 60분 원 고정이고 App Clip 만 쓴다.
- 딱 한 바퀴(360°)는 바깥 줄이다(`ringSize(forAngle:)` 는 `> 360` 일 때만 안쪽).
- 도는 동안은 예전 그대로다(설정 시간 = 한 바퀴, 60분 초과는 60분 원). 워치 · 위젯 · 첫 실행 해 보기는 자기 링을 그려 영향이 없다.
- 확인: DEBUG 빌드에 `-screenshotScene dial -screenshotMinutes 8`. 테스트: `DialLapTests`

### LeeoKit 축하 카드는 화면에 직접 붙인다 (2026-12-08)
`TimerUnifiedView` 의 `CelebrationsHost`. ⚠️ `Color.clear.leeoCelebrations(…)` 를 덮개(`.overlay`)로 화면 위에 얹지 말 것 — **아이패드에서 아래 막대(🔖 · ⚙︎)가 눌리지 않았다**(제보).
LeeoKit 이 바탕에 까는 빈 컨트롤러(`LeeoStoreSheet`)가 화면 전체를 덮어 터치를 가져갔다. 화면(`mainContent`)에 직접 붙이면 그 바탕은 화면 뒤에 깔린다.
첫 실행 그림보다 먼저 붙어 있어 그림이 떠 있는 동안에는 그 밑이다. 스크린샷 장면에서는 붙이지 않는다(실행 내내 같은 값이어야 화면이 다시 만들어지지 않는다).
⚠️ 다른 UI 시험은 `-screenshotScene` 으로 열어 이 카드가 없다. 평소 실행의 아래 막대는 `testSettingsOpensOnBlankStart` 가 본다 — 아이패드 시뮬레이터에서도 돌려 볼 것.

### 기본 타이머 설정 (초기화의 기준점)
`TimerScreenViewModel.DefaultSetup` — **10분 + 종료 3분 전·1분 전 알림 둘**(2026-11-16, 하나뿐이면 "여러 번"이 첫 화면에서 안 보였다).
앱을 갓 설치했을 때 보이는 설정이고, 다음 세 가지가 전부 이 상수 하나를 따라갑니다:

1. `@Published` 초기값 (`mainMinutes`·`selectedOffsets`·`configuredMainSeconds`)
2. `isAtDefaultSetup` — "사용자가 아직 아무것도 안 바꿨다" 판정
3. `resetToDefaultSetup()` — 다이얼 아래 **초기화** 버튼

**기본값을 바꿀 땐 `DefaultSetup` 만 고치세요.** 값을 다른 곳에 다시 적으면 세 곳이 어긋나
"바꾼 적 없는데 저장 버튼이 떠 있는" 상태가 됩니다. `DefaultSetupResetTests` 가 이걸 지킵니다.

`TemplateQuickBar` 의 두 버튼은 **사용자가 뭔가 바꿨을 때만** 나옵니다
(왼쪽 초기화 = `!isAtDefaultSetup`, 오른쪽 템플릿 저장 = 그 위에 "기존 템플릿과도 다를 때").
갓 설치한 상태면 바에는 템플릿 칩만 남습니다.
두 버튼에는 `.layoutPriority(1)` 이 있어야 템플릿 칩 스크롤뷰에 밀려 글자가 잘리지 않습니다.
초기화는 `persistLastUsedConfig` 로 "마지막 사용 설정"까지 기본값으로 덮으므로 재실행해도 유지됩니다.

### 가로로 눕힌 화면 — 원 | 나머지
`TimerMainView` 는 높이가 좁은 가로 화면(`isSideBySide`: 폭 > 높이, `verticalSizeClass == .compact`)에서 **원을 왼쪽 절반, 원 아래 묶음(`cluster`)을 오른쪽 절반**에 둔다.
위아래로 쌓으면 400pt 남짓을 원과 목록이 나눠 가져 원도 글자도 버튼도 읽을 수 없게 작아졌다. 세션 모드의 구간 목록·대본 패널·카운트다운도 아래에서 올라오지 않고 오른쪽에 선다.
- 원(`dial`)과 묶음(`cluster`)은 값 하나씩이고 세로·가로 배치가 **같은 것**을 놓는다. 한쪽 배치에만 조각을 더하지 말 것.
- 가로에서는 세션 모드라고 원을 줄이지 않는다(목록이 옆에 있다). 바깥 구간 링 몫만 조금 덜 쓴다.
- ⚠️ 가로에서는 화면을 아래 막대(🔖·⚙︎) 밑까지 깐다(`TimerUnifiedView`, `bottomBarInset`). 막대 위 영역의 가운데에 두면 막대가 아래만 차지해
  원과 글이 막대 절반만큼 위로 쏠린다. 원은 화면 가운데에 크게 서고, 오른쪽 묶음은 위아래로 막대만큼 똑같이 비운다.
  확인: DEBUG 빌드에 `-screenshotLandscape YES` 를 주면 가로로 열린다(시뮬레이터를 명령줄로 돌릴 길이 없다).
- ⚠️ **세로 세션 모드도 막대 밑까지 깐다**(`TimerUnifiedView.runsUnderBottomBar`, 2026-12-03). 구간 목록만 막대 뒤로 흐르고(`PresentationSectionList.bottomInset` = 스크롤 여백) 대본·카운트다운은 막대 위에서 끝난다. 목록을 막대 앞에서 자르면 유리 막대 뒤가 흰 띠로 남아 불투명한 탭 막대처럼 보였다.
- 가로 프롬프터는 글을 1.4 배로 쓰고(`PresentationScriptPanel.textScale`, Dynamic Type 은 따른다) 위를 비우지 않는다 — 세로 크기 그대로면 넓은 상자에 글이 작게 떴다.

### 원 아래 영역 — 하나의 묶음
원 아래 조각들(구간 길이 칩·기기 연결·템플릿 바/구간 리스트)은 **하나의 `VStack` 으로 묶여**
간격과 좌우 여백을 `TimerMainView` 한 곳에서 받는다. 예전에는 조각마다 제 여백(`spacing * 2` 등)을
갖고 떠 있어서 어떤 건 링에 달라붙고 어떤 건 한참 떨어져, 화면 아래 절반이 "정렬되지 않은 칩
무더기"로 보였다.

- ⚠️ 링과 구간 칩 사이 여백은 **고정값**(`DSSpacing.xxxl`)이다. 화면 높이 비례로 두면 작은
  기기에서 칩이 링에 달라붙어 링의 일부처럼 보인다.
- ⚠️ `DeviceLinkChips` 에 **채운 캡슐을 다시 씌우지 말 것.** 회색 캡슐 두 개가 각각 "연결 안 됨"을
  외치던 시절, 화면 아래 절반에서 **가장 눈에 띄는 것이 실패 문구**였다. 상태 표시지 버튼이 아니다.
- `TemplateQuickBar` 의 버튼 위계 — 초기화는 **아이콘만**(원형), 저장만 채운 캡슐.
  글자를 둘 다 달면 무엇이 주된 행동인지 흐려지고, 아이콘만이라 예전의 글자 잘림 문제도 사라졌다.

### UI Components
- **SectionCountdownList** (`Rereminder/Views/Components/SectionCountdownList.swift`): 실행 중
  원 아래 구간별 카운트다운 목록. 줄은 **남은 시간 숫자와 길이 막대 한 줄**이다. ⚠️ 줄 아래 "시작 20분 후 · 종료 10분 전"은 2026-11-29 에 뺐다 — 되살리지 말 것
  (같은 경계를 두 기준으로 적어 한 구간에 표현이 넷이었다). 경계 시각은 VoiceOver 값으로만 읽는다(`boundaryText`, 키 `%@ after start` · `%@ before end`, 마지막 구간은 "종료").
  목록 높이 몫은 0.22 다(대기 중 맡아 두는 자리도 같은 값이어야 원이 안 뛴다). 앞 구간이 줄어드는 동안 뒤 구간은 제자리에 서 있다가 경계를
  지나면 줄기 시작한다. 색은 링의 구간 색(`SectionPalette`)과 같고 **지금 구간만 100%**.
  길이 비례 막대(`trackWidth`/`fillRatio`)가 함께 붙어 4분/8분/8분이 폭 1:2:2 로 보인다.
  남은 시간은 `TimerSections.remainingSeconds` 하나만 본다.
  알림이 하나뿐이면(구간 1개) 대신 `nextAlertInfo` 가 선다. 테스트: `SectionCountdownBarTests`
  ⚠️ 2.2.0 의 `SectionProgressBar`·`SectionBarLayout`(선형 막대)은 2.2.1 에서 걷어냈고
     **파일도 없다 — 되살리지 말 것.** 같은 시간을 원과 막대 두 군데에 그리면 볼 때마다
     어느 쪽이 무엇인지 골라야 해서 오히려 느리다.
- **DeviceLinkChips** (`Rereminder/Views/Components/DeviceLinkChips.swift`): 원 아래 기기 연결
  상태 칩. **"있어요"라고 답한 기기만**, 안 되면 빗금 심볼이 남고, **연결되면 초록 체크가 2.5초 떴다가 사라진다**(자리는 투명하게 남겨 원 아래가 뛰지 않게).
  **대기 중에도 보인다** — 연결은 타이머를 걸기 *전에* 고쳐야 의미가 있다. 발표 모드에서만 뺀다
  (구간 리스트가 화면 절반을 쓰는 자리라 한 줄이 아쉽다).
  누르면 `DeviceConnectionHelpView` 로 들어간다.
- **DeviceConnectionHelpView** (`Rereminder/Views/DeviceConnectionHelpView.swift`): "그래서
  어쩌라고"에 답하는 화면 — 지금 상태 + 순서대로 할 일 + 그 자리에서 다시 확인.
  칩과 설정 > 내 기기의 상태 줄이 **같은 화면**으로 들어온다. 맥 안내에는 "연결됨 = 최근 10분 안에
  켜져 있었다"는 뜻을 반드시 적어 둔다(안 그러면 "켜 뒀는데 왜 안 뜨지"가 된다).
- ~~Clock / ClockMarkers / TimerRunningView~~ — **2.1.1에서 삭제**. 메인 화면은 자체 렌더링을
  쓰고 있었고(`TimerMainView`), 종 노브가 이미 알림 지점을 표시한다. 그 아래 깔려 있던 주황
  작대기(`ClockMarkers`의 `Rectangle`)는 종이 흐려질 때(울린 뒤 0.35) 혼자 진하게 남아
  "종 밑에 직사각형이 깔린" 것처럼 보였다. 되살리지 말 것 — App Clip(`ClipClock`)도 작대기가 없다.
- **PresentationSectionList** (`Rereminder/Views/Presentation/PresentationSectionList.swift`):
  발표 모드 구간 카드 목록(이름 편집). 구간 계산은 하지 않고 받은 것만 그린다
- **SectionPalette** (`Shared/DesignSystem/SectionPalette.swift`): 구간 색 규칙 —
  링의 호·리스트 점·진행 중 표시가 **같은 구간이면 같은 색**이어야 해서 한 곳에 둔다.
  iPhone·워치가 같은 색을 써야 해서 Shared 에 있다(예전엔 `Rereminder/Views/Components/`)
- **TimerDialRings** (`Rereminder/Views/Components/TimerDialRings.swift`): 다이얼의 링들
  (바탕·남은 시간·구간 색·구간 번호). 화면이 `Plan` 을 만들어 넘기면 그것만 그린다 —
  링이 이상할 때 **값이 틀렸는지(TimerMainView.ringPlan) 그림이 틀렸는지(여기)** 를 갈라 본다.
  ⚠️ 세션 모드 진행 중의 바깥 얇은 링(`SectionOuterRing`)은 지웠다 — 본 링이 도는 동안에도 구간 색을 지켜 같은 지도를 두 번 그렸다. 되살리지 말 것
- **MarkerDragBadge** (`Rereminder/Views/Components/MarkerDragBadge.swift`): 종을 끌 때 뜨는
  두 줄 배지. 색은 부르는 쪽이 링 구간 색으로 정해 넘긴다 (위 "알림 배지" 규칙)
- **TimerButtonStyle** (`Rereminder/Views/Components/TimerButtonStyle.swift`): 원 안의 동그란
  동작 버튼 모양
- **TimePresetButtons** (`Rereminder/Views/Components/TimePresetButtons.swift`): 시간 프리셋 버튼
- **ToastViewModifier** (`Rereminder/Views/Components/ToastViewModifier.swift`): 토스트 메시지

### App Clip (RereminderClip)

**2026-12-09 에 다시 앱에 넣었다**(2026-09-05 에 끊어 두었던 것). 친구에게 소개하기(`ShareAppRow`)가 보내는 링크를
받은 사람이 설치 없이 바로 써 보게 하려는 것이다.
- 메인 앱의 `Embed App Clips` 페이즈 항목과 타겟 의존성 둘 다 `platformFilter = ios` 다(Catalyst 빌드에서 빠진다).
  확인: 빌드한 `Rereminder.app/AppClips/RereminderClip.app` 이 있는지.
- ⚠️ **클립의 기기 종류는 메인 앱과 같아야 한다**(`TARGETED_DEVICE_FAMILY = "1,2"` + 아이패드 방향 넷). 클립만 `1` 이면 업로드가
  "UIDeviceFamily of an App Clip must be equal to parent app" 로 거부된다.
- 버전은 `Config/Version.xcconfig` 를 함께 읽어 메인 앱과 저절로 같다.
- App Store Connect: 기본 경험은 DeployBar 가 지난 버전(2.2.5) 것을 복사해 붙인다. 고급 경험 `https://m1zz.github.io/rereminder` 이 있다.
  ⚠️ 클립을 다시 끊으면 버전에 붙지 않은 기본 경험 초안이 남아 제출이 409 로 막힌다(2026-12-09 겪음). 그 초안을 지우면 된다.
- 이 맥의 개발용 프로파일에는 클립이 없어 서명 빌드(실기기 실행)가 실패한다. 확인은 `CODE_SIGNING_ALLOWED=NO` 빌드나 시뮬레이터로. 배포 서명은 DeployBar 가 한다.
- 초대 페이지 `web/index.html` 의 `apple-itunes-app` 에 `app-clip-bundle-id` 가 있어 아이폰 Safari 에서 클립 카드가 뜬다.

앱의 핵심 가치인 **"끝나기 전 여러 번 알림"**만 남긴 경량 체험판입니다.

- **번들 ID**: `com.xa.toki.Clip` (부모 앱 `com.xa.toki`에 임베드)
- **조작**: 메인 앱과 같은 다이얼 UX입니다. 흰 핸들을 끌어 총 시간을,
  주황 종 노브를 끌어 알림 지점을 정합니다. 시간 프리셋(10·30·60분) 버튼도 있습니다.
- **ClipAlertPlanner**: 총 시간만 받아 알림 지점을 자동 배분합니다(사용자가 종을 옮기기 전 기본값).
  총 시간의 1/3·1/6·1/30 지점을 계산한 뒤 사람이 말하는 단위(10분·5분·1분 등)로 스냅합니다.
  (예: 30분 → 10분·5분·1분 전)
  - 목표에서 2배 넘게 벗어나면 그 알림은 만들지 않습니다.
  - **알림 사이 최소 간격 150초**를 강제합니다. 링이 절대 각도(1° = 10초)라 150초 = 15°인데,
    그보다 가까우면 종 노브가 겹쳐서 집을 수가 없습니다.
    간격을 못 만들면 3개보다 적게 만듭니다 (10분 타이머 → 3분 전·20초 전 2개).
  - 사용자가 종을 한 번이라도 옮기면(`hasCustomizedAlerts`) 시간이 바뀌어도 다시 배분하지 않고,
    총 시간 밖으로 나간 지점만 버립니다.
- **코드 재사용**: `TimerEngine`, `ThemeManager`, 디자인 시스템(DS*), `RingSound`, `AppName`,
  `ring.swift`, `Localizable.xcstrings`를 메인 앱과 공유합니다.
  Xcode 동기화 그룹(`PBXFileSystemSynchronizedBuildFileExceptionSet`)으로 멤버십만 추가하는 방식이라
  파일이 복제되지 않습니다.
- **`ClipClock`**: 시계는 공유하지 않고 클립 전용으로 다시 그렸습니다.
  메인 화면(`TimerMainView.clockView`)은 공유 `Clock.swift`가 아니라 자체 렌더링을 쓰기 때문에,
  `Clock`을 재사용하면 오히려 앱과 달라 보입니다(선 두께 고정 8pt vs 지름의 8.3%, 노브 없음 등).
  `ClipClock`은 메인과 같은 규칙으로 맞췄습니다:
  - 대기 중에는 **절대 각도**(`TimeMapper`, 1° = 10초, 2바퀴까지 / 2바퀴째는 연두)
  - 실행 중에는 남은 비율 + 줄어드는 호 끝의 흰 점
  - 지름의 8.3% 선 두께, `plain` 50% 트랙, 주황 종 노브, 드래그 툴팁
  - 알림 배지도 메인과 같이 두 줄입니다 (아래 "알림 배지" 참고).
- **한 화면 레이아웃 (스크롤 없음)** — 클립은 진입 후 바로 조작할 수 있어야 하므로
  절대 스크롤되지 않아야 하고, **원 크기가 이 화면의 최우선**입니다.
  - `ClipTimerView` 의 세로 스택에서 헤더·칩·프리셋·버튼·안내가 먼저 제 높이를 가져가고,
    **남는 자리를 `clockArea`(GeometryReader)가 전부 받습니다.** 원 크기를 화면 높이의
    고정 비율(예전 0.38)로 잡으면 요소가 하나만 늘어도 넘치므로, 비율로 되돌리지 마세요.
  - `clockSide = min(폭 × 0.88, 높이 − badgeMargin × 2)`
    - `0.88` 은 종 노브가 링 밖으로 나가는 몫(반지름 + 노브 = 지름 × 0.5664)입니다.
      이걸 빼지 않으면 3시·9시 종이 화면 가장자리에서 잘립니다.
    - `badgeMargin`(48pt)은 두 줄 알림 배지가 원 위·아래로 삐져나오는 몫입니다.
  - `clockArea` 만 `.padding(.horizontal, -DSSpacing.xl)` 로 화면 좌우 여백을 되찾아 씁니다.
    배지가 이웃 위로 겹쳐 그려져야 해서 `.zIndex(1)` 도 함께 붙어 있습니다.
  **메인 시계 디자인을 바꾸면 여기도 함께 손봐야 합니다.**
- **테마**: 클립에도 `.tint(themeManager.accentColor)` + `.preferredColorScheme`를 적용합니다.
  이게 없으면 에셋의 `AccentColor`(분홍)가 나와 앱(기본 Ocean 블루 + 다크)과 완전히 달라 보입니다.
- **`APPCLIP` 컴파일 조건**: 클립에는 App Group·위젯·인앱결제가 없으므로,
  `TimerEngine`의 공유 상태 저장 / `WidgetCenter` 갱신 / `AnalyticsManager`(ProGate 의존) 호출을
  `#if !APPCLIP`으로 제외합니다. **Shared 코드를 고칠 때 이 가드를 깨지 않도록 주의하세요.**
- **알림 권한**: `Info.plist`의 `NSAppClipRequestEphemeralUserNotification`으로
  클립 세션(8시간) 동안 알림을 보낼 수 있습니다.
- **호출 URL**: `?minutes=N` (1~120) 쿼리로 시작 시간을 지정할 수 있습니다.
- **고급 App Clip 경험 / 도메인 연결** — GitHub Pages (`M1zz/m1zz.github.io` 저장소):
  - 초대 URL: `https://m1zz.github.io/rereminder/`
  - 클립 엔타이틀먼트: `com.apple.developer.associated-domains` = `appclips:m1zz.github.io`
  - AASA: `m1zz.github.io/.well-known/apple-app-site-association` 의 `appclips.apps` 에
    `QGAQ3AY3R3.com.xa.toki.Clip` 포함.
    ⚠️ **FindMe 클립과 같은 파일을 공유합니다. 고칠 때 기존 항목을 지우지 마세요.**
  - 저장소 루트에 `.nojekyll` 이 있어야 `.well-known` 폴더가 서빙됩니다.
  - GitHub Pages 는 이 파일을 `application/octet-stream` 으로 주지만 **Apple 은 문제없이 파싱합니다.**
    (문서에는 `application/json` 이 요구사항이라 적혀 있으나 실제로는 통과 — FindMe 로 검증됨)
  - 검증: `curl https://app-site-association.cdn-apple.com/a/v1/m1zz.github.io`
    (Apple CDN 캐시라 푸시 직후에는 옛 내용이 나올 수 있음)
  - 랜딩 페이지 원본은 `web/index.html`. 고치면 블로그 저장소로 복사해 푸시.
  - **앱 소개 페이지(`docs/index.html` → `m1zz.github.io/Rereminder/`, 대문자 R)에서
    이 초대 URL(소문자 r)로 가는 링크가 내비·히어로 보조 CTA·푸터 세 군데 있습니다.**
    두 페이지는 배포처가 달라(이 저장소 `docs/` vs 블로그 저장소) 경로 대소문자도 다릅니다.
    자세한 건 `web/README.md` 참고.
  - **도메인을 바꾸면 엔타이틀먼트·AASA·App Store Connect 세 곳을 모두 고쳐야 합니다.**
  - **웹 페이지는 기기 언어를 보고 언어를 고른다**(`web/index.html` 은 한국어·영어, 나머지 셋은 10개 언어 —
    `docs/index.html`·`support.html`·`privacy.html`). `navigator.languages` 를 앞에서부터 훑어
    지원하는 언어가 나오면 그것이고, 오른쪽 위 선택 메뉴로 바꿀 수 있다.
    ⚠️ **저장 키는 네 페이지가 모두 `rereminder-lang` 이어야 한다** — 다르면 소개 페이지에서
    고른 언어가 지원·개인정보 페이지로 이어지지 않는다(예전에 `docs/index.html` 만 `lang` 을
    써서 실제로 끊겨 있었다). ⚠️ **자동 감지 결과는 저장하지 않는다** — 저장하면 기기 언어를
    바꿔도 첫 방문에 감지한 언어가 계속 따라온다. 자세한 건 `web/README.md` 참고.
- **주의**: 클립 버전(`MARKETING_VERSION`)은 메인 앱과 **반드시 일치**해야 제출이 통과합니다.

### 친구에게 소개하기 (ShareAppRow, 2026-12-09 · QR 초대 카드 2026-12-13)
설정 ▸ 요금제와 응원 끝의 한 줄. 누르면 **QR 초대 카드** 시트가 뜬다(다이얼 그림 · 한 줄 · QR · 주소). 옆 사람은 카메라로 비추고, 멀리 있는 사람에게는 카드를 그림으로 보낸다(메시지에 주소도 함께).
QR 과 주소는 **App Clip 초대 페이지**(`https://m1zz.github.io/rereminder/`)다 — App Store 링크가 아니다.
아이폰에서 받은 사람은 클립으로 바로 써 보고, 다른 기기는 같은 페이지의 웹 데모와 App Store 링크를 본다. 문구는 LeeoKit `LeeoShareText` + 카탈로그의 한 줄.
- 카드는 그림으로 나가서 크기 · 색 · 글자 크기를 못박는다(`InviteCard`). 다이얼은 `Assets.xcassets/InviteDial`.
- **아이콘을 바꾸면 세 그림을 다시 뽑는다**(`scripts/app_icon/clip_card.swift`): `InviteDial`(600×600 `dial`) · 클립 카드 `web/appclip-card-1800x1200.png` · 초대 페이지 미리보기 `web/og-1200x630.png`.
- ⚠️ 클립 카드 그림(1800×1200)은 App Store Connect 에 **사람이 올린다**(기본 경험은 버전 페이지 ▸ App Clip, 고급 경험은 App Clip 경험 ▸ 편집). 2026-12-13 까지 걸려 있던 것은 7월의 잘린 스크린샷이다.
- 시험: `RereminderUITests/testInviteCardShowsQR`

### Models
- **Timer**: 타이머 데이터 구조
- **TimerRecord**: 타이머 사용 기록
- **RereminderTimerData**: 타이머 공유 데이터
- **TimerActivityAttributes**: Live Activity 속성

## Claude와 작업할 때 가이드라인

### 1. 코드 변경 전
- 항상 관련 파일을 먼저 읽고 이해하기
- 기존 코드 스타일과 패턴 유지하기
- Shared 모듈 변경 시 iOS, Watch, Widget 모두에 영향 고려

### 2. 새 기능 추가 시
1. 관련 Model이 필요한지 확인 (Shared/Models/)
2. 비즈니스 로직은 ViewModel 또는 Manager에 구현
3. UI는 View 또는 Components에 구현
4. 플랫폼 간 공유가 필요하면 Shared 모듈 활용

### 3. 버그 수정 시
1. 버그 재현 조건 파악
2. 관련 파일 분석 (TimerEngine, AppStateManager 등)
3. 최소한의 변경으로 수정
4. 사이드 이펙트 확인

### 4. 리팩토링 시
- 기능 변경 없이 구조만 개선
- 한 번에 하나의 리팩토링 작업만 수행
- 테스트 가능한 단위로 커밋

### 5. 문서화
- 복잡한 로직에는 주석 추가
- Public API에는 문서 주석 작성
- 이 claude.md 파일을 주요 변경사항마다 업데이트

## 테스트 체크리스트

### iOS 앱
- [ ] 타이머 시작/정지/리셋 동작 확인
- [ ] 알림 설정 및 발송 확인
- [ ] 백그라운드 동작 확인
- [ ] Live Activity 표시 확인

### Watch 앱
- [ ] iOS 앱과 동기화 확인
- [ ] Watch 독립 실행 확인
- [ ] 컴플리케이션 업데이트 확인

### 확인할 때까지 알림
- [ ] 설정 > 알림 > 타이머가 끝나면에서 반복을 켜고, 타이머가 끝난 뒤 계속 울리는지
- [ ] 알림을 길게 눌러 **정지**를 누르면 그 뒤로 안 울리는지
- [ ] **다시 알림**을 누르면 5분 뒤에 다시 오는지
- [ ] 알림을 그냥 탭해 앱을 열어도 멈추는지 (열었는데 계속 울리면 고장으로 읽힌다)
- [ ] 되풀이가 우는 동안 **앱을 직접 열면** 확인(✓) 화면이 뜨는지
- [ ] 워치에서 타이머를 걸고 확인하지 않으면 30초 뒤 iPhone 도 울리는지
- [ ] 한쪽에서 정지하면 **다른 기기도** 멈추는지 (핵심 약속)
- [ ] 반복을 끈 상태(기본값)에서는 예전처럼 한 번만 울리는지

### 워치 실행 화면 (둥근 사각 링)
- [ ] 40mm 에서 아래 버튼이 잘리지 않는지
- [ ] 상태 줄이 시스템 시계와 겹치지 않는지
- [ ] 알림 종(주황 점)이 링 위 제자리에 찍히는지 (호 끝과 어긋나면 안 된다)
- [ ] 끝나면 00:00 + 확인 버튼 하나로 바뀌는지 (음수 시간이 뜨면 안 된다)

### 워치 cold launch 복원
- [ ] 타이머를 걸고 앱을 완전히 종료 → 다시 열면 **지나간 만큼 줄어든 상태로** 이어지는지
      (30:00 으로 되감기면 `start()` 가드가 빠진 것)
- [ ] 그 화면에서 정지(✕)를 누르면 화면이 닫히고 설정으로 돌아오는지
- [ ] 일시정지한 채로 종료 → 다시 열면 멈춘 그대로이고, 재개하면 꺼져 있던 시간이 빠지는지
- [ ] 타이머가 끝난 뒤 열면 설정 화면으로 돌아오는지(음수 시간이 뜨면 안 된다)

### 워치 스마트 스택 위젯
- [ ] 스마트 스택 편집(화면 아래에서 위로 쓸어올림 → 길게 누름 → +)에 두번알림이 뜨는지
- [ ] 실행 중 카드의 남은 시간·"다음" 알림이 **앱 화면과 같은 값**인지
- [ ] 일시정지하면 카드 숫자가 멈추는지 (흘러가면 `endDate` 가 nil 이 아니라는 뜻)
- [ ] 앱을 완전히 종료해도 카드가 계속 정확한지 (시작 시각으로 세므로 정확해야 한다)
- [ ] 타이머를 정지하면 카드가 "활성 타이머 없음"으로 돌아오는지 (유령 카드 확인)
- [ ] 워치 페이스 컴플리케이션(원형·한 줄·모서리)에도 붙는지

### 위젯
- [ ] 홈 화면 위젯 표시 확인
- [ ] 잠금 화면 위젯 표시 확인
- [ ] 위젯에서 타이머 제어 확인
- [ ] (실기기) 쉬는 위젯의 저장한 설정을 누르면 앱이 열리며 그 설정으로 바로 시작하는지 — 앱을 완전히 끈 상태에서도
- [ ] (실기기) 제어센터 '저장한 설정 시작' 버튼을 길게 눌러 고른 설정으로 시작하는지, 타이머가 도는 중에 누르면 덮지 않는지

### App Clip
- [ ] 시간 프리셋 선택 시 알림 3개 지점이 갱신되는지
- [ ] 실기기에서 백그라운드 3번 알림 수신 확인 (시뮬레이터로는 검증 불가)
- [ ] 전체 앱 유도 `SKOverlay` 표시 확인
- [ ] 호출 URL `?minutes=N` 으로 시작 시간이 반영되는지

## 아이폰 듀오 (접히는 아이폰)

`Rereminder/Views/Fold/` — 접힘 셈(`FoldLayout`)·시트와 알림창 비키기(`FoldPresentationGuard`)는
**클립키보드에서 옮겨 온 것**이다(2026-10-17). 두 앱이 같은 규칙을 따라야 하므로 고칠 때는 양쪽을 함께 보고,
언젠가 LeeoKit 으로 합친다. 규칙의 근거는 클립키보드 `DesignSystem/FoldLayout.swift` 머리 주석.

- **접으면 지금 화면 그대로다.** 바깥 화면(466×678pt)·보통 아이폰·맥은 `FoldLayout.single` 이라 아무것도 바뀌지 않는다.
- 펴면(안쪽 화면 669×951pt) **다이얼 | 계획**: 다이얼 화면(`NavigationStack` + 하단 막대 통째로)이 고르는 쪽
  판(가로면 왼쪽, 세로면 아래)에, `FoldTimerCompanion` 이 결과 쪽 판(오른쪽, 위)에 선다(`TimerUnifiedView.mainContent`).
  - 대기 중: 구간마다 시작 → 끝 · 길이 · 종마다 **실제로 나갈 문구**(`Timer.prealertMessage`). 세션 모드면 구간을 눌러 그 자리에서 대본을 쓴다.
  - 실행 중: 판 폭을 다 쓰는 남은 시간 + 지금 구간 + 구간별 카운트다운. 반쯤 접어 발표대에 세우면 이 판이 선다.
    구간이 바뀌면 바탕이 그 구간 색으로 물든다.
  - ⚠️ 그 판이 서 있는 동안 다이얼 쪽은 구간 칩(`SectionLengthBar`)·카운트다운을 그리지 않는다(같은 것을 두 번 그리지 않는다).
- ⚠️ **접힌 선 앞뒤 24pt 에는 아무것도 두지 않는다.** 다이얼·배지는 `TimerMainView` 의 `GeometryReader` 가 판 크기로
  재므로 저절로 판 안에 들고, 하단 막대는 `NavigationStack` 째 판에 갇힌다. 시트·알림창은 `FoldSheetGuard`·`FoldAlertRouter`
  가 띄우는 길에서 붙잡는다. 창 가득 덮는 화면(온보딩)은 `.foldConfined()`.
- ⚠️ 펴고 접는 순간 다이얼 화면을 다시 만든다(들어가 있던 설정은 처음으로). 타이머 상태는 `screenVM` 에 있어 이어진다.
- ⚠️ **Xcode 27.1 로 빌드해야 듀오 배치가 켜진다.** 27.0 빌드는 듀오에서 호환 틀(아이폰 크기)로 뜬다.
- 확인(개발용, DEBUG): `-FoldPretend` = 아이폰 시뮬레이터 창을 세로로 편 화면으로 본다.
  가로는 아이패드 시뮬레이터에서 `xcodebuild … TARGETED_DEVICE_FAMILY=1,2` 로 빌드하고 `-FoldPreview -FoldPreviewLandscape`
  (⚠️ 그 설정을 pbxproj 에 넣지 말 것 — 아이패드 스크린샷 요구가 생긴다. 위 "Mac" 절). 27.x 에는 시뮬레이터 창 앱이 없어 회전·펼치기를 명령줄로 못 한다.
- 테스트: `FoldLayoutTests`(7, 같은 파일에 `FoldPlanMessageTests` 1)·`FoldPresentationGuardTests`(3)
- 아직 안 한 것: 실기기 확인, 설정 목록 | 자세히, 펼친 채 바깥 화면을 발표자 쪽 타이머로(API 확인 필요)

## visionOS — 창이 유리다 (GlassLegibility)

`Rereminder/Views/Components/GlassLegibility.swift`. 2.3.9 (38) 이 "글자가 읽기 어렵다"(Guideline 4)로 거절됐다(2026-11-18).
아이폰 화면이 반투명 유리 창에 그대로 올라가 구간 색 글자(특히 보라)가 뒤 배경에 묻혔고, `systemGray6` 카드는 검은 판으로 떴다.

- **글자·작은 심볼에 쓰는 색은 `.onGlass` 를 붙인다**(visionOS 에서만 흰색을 섞어 밝게, 다른 기기는 그대로). 링·종·점처럼 채운 도형은 구간 색 그대로다.
- **카드 바탕은 `Color.dsCard` · `Color.dsCardSecondary`** 를 쓴다. ⚠️ 새 화면에 `Color(.systemGray6)`·`secondarySystemBackground` 를 직접 쓰지 말 것.
- 글자 크기는 하한만 올린다(`ContentView`, `DynamicTypeSize.xxLarge...`). 더 크게 고른 사람의 설정은 따른다.
- ⚠️ 고칠 때 화면으로 확인하지 못했다(visionOS 시뮬레이터 런타임이 없었다). 확인은 `scripts/capture_vision_screenshots.sh`.

## Mac (Mac Catalyst)

메인 앱은 **Mac Catalyst 로 함께 빌드된다**(`SUPPORTS_MACCATALYST = YES`,
`TARGETED_DEVICE_FAMILY[sdk=macosx*] = "2,6"`). 2026-07-26 에 한 번 껐다가(`8a4dd74`) 2.1.1 에서 되살렸다 —
앱은 온보딩·기기 안내·연결 칩에서 맥을 계속 이야기하는데 정작 설치가 불가능한 상태였다.

- **App Clip 은 iOS 전용이다.** 임베드 항목에 `platformFilter = ios;` 가 붙어 있어야 한다.
  없으면 Catalyst 빌드가 *"target is built for macOS but contains embedded content built for
  the iOS platform (RereminderClip.app)"* 로 실패한다.
- **iPad 를 지원한다(2026-11-15).** 메인 앱 `TARGETED_DEVICE_FAMILY = "1,2,7"`, 위젯 `"1,2"`. 아이패드 방향 네 개가 다 적혀 있어 멀티태스킹이 된다.
  App Store 에 **아이패드 스크린샷**이 필요하다. 화면은 아이폰과 같은 `TimerMainView` 이고, 가로로 넓으면(`horizontalSizeClass == .regular`) 원 | 내용으로 선다(접는 아이폰을 편 화면은 빼고).
  아래는 지원하지 않던 시절의 기록이다.
- ~~iPad 는 지원하지 않는다. `TARGETED_DEVICE_FAMILY` 는 SDK 조건으로 갈라 둔다.~~
  ```
  TARGETED_DEVICE_FAMILY = 1;                      // iOS 빌드 = iPhone 전용
  "TARGETED_DEVICE_FAMILY[sdk=macosx*]" = "2,6";   // Catalyst 빌드에서만 iPad+Mac
  ```
  메인 앱과 위젯 확장에 걸려 있고, App Clip 은 `1` 하나만 둔다(Catalyst 에서 아예 빠지므로).
  Catalyst 는 iPad 앱을 바탕으로 만들어져 iPad(`2`)를 요구하는데, 그 값이 iOS 빌드까지
  번지면 **iOS 앱이 iPad 앱이 되어 App Store 에 iPad 스크린샷을 내야 한다.** 이 앱은 iPad 화면을
  만든 적이 없으므로 조건부로 잘라 둔 것. 결과: iOS `UIDeviceFamily = [1]`, Catalyst = `[6]`.
- ⚠️ 위 조건을 지우고 `"1,2"` 로 되돌리면 업로드가 두 번 거부된다(2026-08-20 에 겪음):
  1. *"The UIDeviceFamily of an App Clip ('[1]') must be equal to ... parent app ('[1, 2]')"*
     — 클립도 `"1,2"` 로 맞춰야 한다
  2. 그다음엔 *"you need to include all of the ... orientations to support iPad multitasking"*
     — iPad 를 지원하면 `..._iPad` 방향 네 개를 전부 적어야 한다
  둘 다 "iPad 를 지원하겠다"는 전제에서만 필요한 작업이다. 지원할 생각이 없으면 조건부 설정을 유지할 것.
- 메뉴 막대 번들(`RereminderMenuBar`)은 반대로 `platformFilter = maccatalyst` 로 Catalyst 에서만
  들어간다. Catalyst 전용 엔타이틀먼트는 `CODE_SIGN_ENTITLEMENTS[sdk=macosx*]` 로 연결돼 있다.
- ⚠️ **iOS 배포 타깃이 26.0 이라 Catalyst 앱은 macOS 26 이상에서만 돈다**
  (`LSMinimumSystemVersion = 26.0`). 더 낮은 맥을 지원하려면 iOS 타깃부터 낮춰야 한다.
- ⚠️ **App Store Connect 에 macOS 플랫폼을 따로 추가하고 별도 심사를 받아야** 맥에 설치된다.
  빌드 설정만 켠다고 스토어에 나타나지 않는다.
- 빌드 확인: `xcodebuild -scheme Rereminder -destination 'platform=macOS,variant=Mac Catalyst' build`
- ⚠️ **맥에서 `.pickerStyle(.wheel)` 을 쓰지 말 것 — 앱이 죽는다.** `UIPickerView` 는 "Mac에 최적화"(기기 종류 6)에서 지원되지 않아
  화면에 올라가는 순간 예외를 던진다. 2.3.12 빌드 42 까지 맥에서 가운데 시간을 누르면 죽었다(2026-11-18, 심사 녹화를 찍다 발견).
  휠 자리에는 `numberWheelStyle()`(`Views/Components/NumberWheelStyle.swift`, 맥에서는 메뉴)을 쓴다.
- 심사용 화면 녹화(맥): `scripts/record_mac_review.sh`. 답장 글은 `docs/app-review/review-information.md`.
  `-dev.forceFree YES`(DEBUG 전용, `StoreManager.isForcedFree`)는 구매 기록이 있는 기기에서도 화면만 무료 사용자로 본다. 기록은 건드리지 않는다.
- 맥에서는 자기 자신의 연결 상태를 보여주지 않는다(`DevicePresence` 가 자기 기기를 세지 않으므로
  그대로 두면 "Mac 연결 안 됨"이 늘 떠 있다).

### 앱 이름 — 타겟마다 `InfoPlist.xcstrings` 가 있어야 한다
`INFOPLIST_KEY_CFBundleDisplayName = "두번알림"` 이 메인 앱·워치 앱·App Clip 세 타겟의 빌드
설정에 박혀 있다. 이 값은 **생성된 Info.plist 의 기본값**일 뿐이고, 언어별 이름은 각 타겟 폴더의
`InfoPlist.xcstrings` 가 만든다(`<lang>.lproj/InfoPlist.strings` 로 컴파일돼 기본값을 덮는다).

- ⚠️ **그 파일이 없는 타겟은 전 언어에서 한국어 이름이 나온다.** 2.2.4 까지 카탈로그가
  메인 앱에만 있어서, 영어권 사용자의 iPhone 홈 화면은 "Rereminder" 인데 **Apple Watch 앱
  목록에는 "두번알림"** 이 떴다(App Clip 도 같았다). 워치 화면 문구는 영어라 이름만 한국어로
  남아 더 눈에 띈다.
- 지금은 셋 다 갖고 있다 — `Rereminder/`·`RereminderWatch/`·`RereminderClip/InfoPlist.xcstrings`.
  **새 타겟에 사용자에게 보이는 이름을 붙일 때는 카탈로그도 함께 만들 것.**
- 세 폴더 모두 Xcode 동기화 그룹이라 **파일을 넣으면 자동으로 잡힌다**(pbxproj 배선 불필요).
- 검증법: 빌드한 번들에서 언어별로 확인한다. `Info.plist` 만 보면 늘 기본값이라 못 잡는다.
  ```bash
  plutil -p <번들>/en.lproj/InfoPlist.strings | grep DisplayName   # Rereminder 여야 한다
  ```
- ⚠️ **App Store Connect 의 인앱결제 이름은 이것과 별개다.** 지금 `com.xa.toki.pro` 의 표시
  이름이 한국어("두번알림 pro") 하나뿐이라 **미국 스토어 리스팅과 결제 확인 시트에 한국어가
  나간다.** ASC 의 인앱결제 > 현지화에서 영어를 추가해야 한다(코드로는 못 고친다).
  앱 안에서는 안 샌다 — 페이월은 지역화된 `AppName.pro` 를 쓰고, ASC 이름을 읽는
  `StoreManager.proDisplayName` 은 어느 화면에서도 쓰이지 않는다.

### 앱 아이콘 — Icon Composer 문서 (`Rereminder/AppIcon.icon`)
앱의 링 그대로다: 구간 색 링(파랑·초록·보라) + 흰 종 둘 + 가운데 `4:59`. 유리 질감·다크·틴트·투명은 시스템이 이 문서에서 만든다.
- 레이어는 `Assets/` 의 SVG 넷(`ring`·`bells`·`digits`·`digits-dark`)이고 `scripts/app_icon/build_icon.py` 가 다시 만든다
  (숫자 윤곽선은 `glyphs.swift "4:59" 172 > digits.path` 로 먼저 뽑는다. 아이콘 레이어는 글꼴을 싣지 못한다).
- 확인: `…/Icon Composer.app/Contents/Executables/ictool AppIcon.icon --export-image --output-file out.png --platform iOS --rendition <Default|Dark|TintedDark|TintedLight|ClearLight|ClearDark> --width 512 --height 512 --scale 1`
- ⚠️ 숫자 레이어는 틴트에서 흰 글자(`digits-dark.svg`)를 쓴다. 어두운 글자를 그대로 두면 틴트·투명 모드에서 숫자가 사라진다.
- ⚠️ 메인 앱의 `AppIcon.appiconset` 은 지웠다(둘이 같은 이름이면 어느 쪽이 나가는지 헷갈린다). 워치(어두운 판)·App Clip(밝음·어두움·틴트)은 같은 SVG 로 만든 꽉 찬 사각 PNG 다 — `scripts/app_icon/flat_icon.swift`. 웹의 `docs/icon.png`·`app-icon.jpeg` 도 새 아이콘이다(2026-11-15). 옛 자명종 그림은 레포에 남아 있지 않다. 아이콘을 바꾸면 이 넷도 다시 뽑을 것.

### 지원 언어는 10개다 (2.3.0)
`ko`·`en`·`ja`·`zh-Hans`·`zh-Hant` 에 **`de`·`fr`·`es`·`pt-BR`·`it`** 를 더했다(2026-09-30).
유럽·남미를 고른 이유는 결제율 — 이 앱은 Pro 를 파는 앱이라 설치 수보다 결제로 이어지는 시장이 먼저다.
언어 목록이 들어가는 곳은 **네 곳이고 늘 같아야 한다**: `knownRegions`(pbxproj) ·
`Localizable.xcstrings`(+ 세 타겟의 `InfoPlist.xcstrings`) · `deploy.env` 의 `LOCALES` ·
`scripts/check_localization.py` 의 `LANGS`.

- **용어 고정** (새 문구도 같은 말을 쓸 것 — 갈라지면 같은 기능이 두 이름을 갖는다):
  | | de | fr | es | pt-BR | it |
  |---|---|---|---|---|---|
  | 세션 모드 | Session-Modus | mode Séance | Modo sesión | Modo Sessão | Modalità Sessione |
  | 구간 | Abschnitt | partie | sección | etapa | sezione |
  | 예비 알림 | Vorwarnung | pré-alerte | aviso previo | pré-alerta | preavviso |
  | 템플릿 | Vorlage | modèle | plantilla | modelo | modello |
  | 대본 | Skript | notes | guion | roteiro | copione |
  | 호칭 | du | vous | tú | você | tu |
- 스페인어는 **한 벌로 스페인·중남미를 함께** 쓴다(중립 스페인어). ASC 의 es-ES·es-MX 에 같은 글이 들어간다.
- 독일어 단위는 `Min.`·`Sek.` 다 — `m` 하나만 쓰면 "미터"로 읽힌다.
- ⚠️ **스토어 페이지에 언어를 추가하는 건 사람이 한다**(ASC ▸ 앱 정보 ▸ 현지화). 없으면 릴리즈노트·문구·
  스크린샷이 올라갈 자리가 없다. 인앱결제 표시 이름의 현지화도 따로다(위 "앱 이름" 절).
- 웹 페이지(소개·지원·개인정보)도 **10개 언어**다. 지원·개인정보는 언어마다 본문 블록 한 벌
  (`<div data-lang="…">`), 소개 페이지는 `i18n` 사전 + 데모 `STR` 사전이다. 언어 고르기는 셋 다
  **선택 메뉴**다 — 버튼 10개는 휴대폰 폭을 넘는다. 기기 언어 감지는 `zh-*` → 간체/번체, `pt-*` → `pt-BR`,
  나머지는 언어 코드 앞부분으로 맞춘다. ⚠️ `web/index.html`(App Clip 초대)은 한국어·영어뿐이다 — 클립이 꺼져 있어 미뤘다.
- 지원·개인정보 페이지의 **앱 메뉴 경로(`<span class="ui">`)와 버튼 이름은 `Localizable.xcstrings` 의 값을 그대로** 쓴다
  (설정 › 의견 보내기 › 피드백 보내기 · 설정 › 정보 · 알림 방식 · 내 기기 · 구매 복원 · 다시 확인).
  ⚠️ 설정 화면의 섹션 이름을 바꾸면 이 경로도 10개 언어 모두 고칠 것 — 2.3.0 전까지 피드백이 Help 밖으로
  옮겨졌는데 페이지는 계속 "설정 › 도움말 › 피드백 보내기"라고 적고 있었다.
  "iOS 설정 › 집중 모드" 처럼 **iPhone 설정 앱**의 경로는 앱 문구가 아니라 Apple 공식 용어를 따른다.
- 소개 페이지의 **Pro 목록은 `ProGate.Feature` 와 같아야 한다.** 2.3.0 전까지 "예비 알림 무제한·알림 문구·테마 색"을
  Pro 로 적고 있었다(개편 전 결제 구조). 결제 구조를 바꾸면 이 목록도 10개 언어 모두 고칠 것.
- 공용 모듈 화면(피드백·페이월 등)은 **LeeoKit** 번역을 쓴다. 2.3.0 에 LeeoKit 을 2.9 → **3.14** 로 올렸고
  (3.x 는 `RereminderSpec` 에 `legal`·`monetization` 을 요구한다), 새 5개 언어 번역은 LeeoKit 쪽에 들어갔다.
- 2.3.0 을 준비하며 **한국어 오역 다섯 개**를 잡았다 — 알림의 정지 버튼이 "타이머 정지됨",
  권한 상태 "알 수 없음"이 "Pro로 업그레이드", "시간 직접 입력"이 "두번알림 앱을 엽니다" 등.
  키와 값이 한 칸씩 밀려 들어간 흔적으로 보인다. 새 언어를 번역할 때 영어와 대조하다 드러났다.

### 앱스토어 스크린샷 — 스크립트로 찍고 스크립트로 꾸민다
언어 10개 × 4장을 손으로 맞추면 다음 릴리즈에 똑같이 다시 찍을 수 없다. 그래서 두 단계 모두 스크립트다:

```bash
scripts/capture_screenshots.sh [언어 ...]          # → docs/screenshots/raw/<언어>/ (원본, 1320×2868)
python3 scripts/make_marketing_screenshots.py [언어 ...]  # → docs/screenshots/marketing/<언어>/ (1242×2688)
```
- 화면 상태는 **DEBUG 빌드에만 있는** `ScreenshotScene`(`Rereminder/Modules/ScreenshotScene.swift`)이
  실행 인자 `-screenshotScene <dial|running|session|sessionRunning>` 로 세운다. 장면이 걸리면 안내·팁·
  기기 질문·알림 권한 창을 전부 건너뛴다. 구간 이름·대본 예시는 사용자 글이라 카탈로그가 아니라 그 파일에 언어별로 있다.
- DeployBar 는 `docs/screenshots/marketing/<언어>/` 를 그 언어 칸에 올린다(제출본 폴더가 원본 폴더를 이긴다).
  ⚠️ `marketing/` 바로 아래나 `appstore-65/` 처럼 **언어 없는 제출본 폴더를 다시 만들지 말 것** — 옛 한국어
  한 벌(2.3.0 에 지웠다, "발표 모드" 시절 화면)이 그런 폴더였다.
- 헤드라인은 `make_marketing_screenshots.py` 의 `COPY` 에 언어별로 있다. 세션 모드 이름은 앱 안 번역과 같은 말을 쓴다.
- **아이패드**: `DEVICE=ipad scripts/capture_screenshots.sh` → `raw-ipad/<언어>/`(2064×2752), `make_marketing_screenshots.py --ipad` → `marketing/<언어>/ipad-*.png`.
  한 장면만 다시: `ONLY=02:running`. 도는 숫자가 바뀌는 순간에 걸려 번지면 `SHOT_DELAY=6.5` 로 그 언어만 다시 찍는다.
  ⚠️ 구간 이름·대본은 기기에 남으므로 타이머 장면(`dial`·`running`)은 그것을 비운다 — 안 비우면 앞 언어의 이름이 가운데에 남는다.
- **맥**: `scripts/capture_mac_screenshots.sh` → `raw-mac/<언어>/`(창 920×1240), `make_marketing_screenshots.py --mac` → `marketing/<언어>/mac-*.png`(2880×1800).
  시뮬레이터가 아니라 **이 맥에서 진짜 앱과 같은 컨테이너로** 띄운다. 그래서 장면 실행(`RereminderApp.isScreenshotRun`, DEBUG)은
  저장소를 메모리로만 열고 iCloud 타이머 동기화·기기 표시·알림 예약·사용 통계·백업 금고를 건너뛰며, 스크립트가 진짜 앱 설정을 떠 두었다가 되돌린다.
  ⚠️ 번들 ID 를 바꾼 권한 없는 복사본으로 찍으려 하지 말 것 — LeeoKit 이 CloudKit 을 여는 순간 죽는다.

### 중국어(간체·번체) 지원 — 두 언어이지 한 언어가 아니다
`zh-Hans`(중국 간체)와 `zh-Hant`(대만·홍콩 번체) 를 2026-09-08 에 넣었다. 언어 목록은 네 곳이
같아야 한다 — `knownRegions`(pbxproj) · `Localizable.xcstrings` · `deploy.env` 의 `LOCALES` ·
`scripts/check_localization.py` 의 `LANGS`. 하나라도 빠지면 게이트와 실제가 갈라진다.

- ⚠️ **번체를 간체의 자동 변환으로 만들지 말 것.** 글자만 바꾸면 대만 사용자에게는 어색한 대륙
  용어가 그대로 남는다. 실제로 갈리는 말들:
  설정 `设置`/`設定` · 템플릿 `模板`/`範本` · 위젯 `小组件`/`小工具` ·
  잠금화면 `锁定屏幕`/`鎖定畫面` · 홈 화면 `主屏幕`/`主畫面` · 다이나믹 아일랜드 `灵动岛`/`動態島` ·
  Live Activity `实时活动`/`即時動態` · 단축어 앱 `快捷指令`/`捷徑` · 메뉴 막대 `菜单栏`/`選單列` ·
  저장 `保存`/`儲存` · 기본값 `默认`/`預設` · 탭 `点按`/`點一下` · Digital Crown `数码表冠`/`數位錶冠`.
  따옴표도 다르다 — 간체는 `“ ”`, 번체는 `「 」`.
- **용어 고정**: 세션 모드 = `分段模式`(구간을 나눠 운영한다는 뜻을 그대로 쓴다. 대륙·대만 공통),
  구간(Section) = `分段`, 예비 알림(Pre-alert) = `提前提醒`, 타이머 = `计时器`/`計時器`,
  대본(Script) = `讲稿`/`講稿`. **이 다섯은 화면 여러 곳에 흩어져 있으므로 새 문구를 쓸 때도 같은
  말을 쓸 것** — 갈라지면 같은 기능이 두 이름을 갖는다.
- **앱 이름은 `Rereminder` 그대로 둔다**(일본어와 같은 선택). 중국어 이름을 새로 만들면
  App Store 리스팅·검색어·이 문서의 고유명사가 전부 갈라진다. 바꾸려면 세 타겟의
  `InfoPlist.xcstrings` 와 `app_name`·`app_name_notification`·`app_name_pro` 를 함께 고칠 것.
- ⚠️ **`LOCALES` 에 적어도 App Store 페이지에 그 언어 현지화가 없으면 릴리즈노트가 올라가지
  않는다.** App Store Connect ▸ 앱 정보 ▸ 현지화에서 **간체 중국어·번체 중국어를 사람이 추가**
  해야 한다(`docs/OPERATIONS_CHECKLIST.md`). 인앱결제 표시 이름도 별개다 — 위 "앱 이름" 절 참고.
- ⚠️ **웹 페이지 넷(`web/index.html`, `docs/index.html`·`support.html`·`privacy.html`)은 아직
  한국어·영어뿐이다.** 앱만 중국어가 되고 소개·지원 페이지는 영어로 남아 있다.
- 검증: `python3 scripts/check_localization.py` 로 구멍을 잡고, 빌드한 번들에서 실제로 확인한다.
  ```bash
  plutil -p <번들>/zh-Hant.lproj/Localizable.strings | grep '"Settings"'   # 設定 여야 한다
  ```

## ⚠️ 빌드가 번역 카탈로그를 다시 쓴다 (2026-12-22)
`xcodebuild` 는 빌드할 때 `Localizable.xcstrings` · `AppShortcuts.xcstrings` · `InfoPlist.xcstrings` 를 고친다. 특히 **타겟 하나만 따로 빌드하면**(`-target RereminderWatch`)
그 타겟에 안 보이는 키를 지우거나 stale 로 찍고 번역 상태를 `needs_review` 로 바꾼다 — 초대 카드 문구가 통째로 사라진 채 커밋된 적이 있다.
- 커밋 전에 `git diff --stat -- '*.xcstrings'` 를 볼 것. 넣은 문구 수보다 줄이 훨씬 많으면 빌드가 쓴 것이다 → `git checkout` 으로 되돌리고 문구만 다시 넣는다.
- `git add -A` 로 한꺼번에 담지 말 것. `python3 scripts/check_localization.py` 는 커밋 직전에 돌린다.

## 빌드 환경
- **Xcode**: 15.0+
- **iOS Deployment Target**: iOS 26.0 (프로젝트 설정 기준 — 문서에 16.0 으로 적혀 있던 건 옛날 값)
- **watchOS Deployment Target**: watchOS 11.6
- **Swift Version**: Swift 5.9+

- **컴파일 캐시**: Debug 에 `COMPILATION_CACHE_ENABLE_CACHING = YES`(프로젝트 수준). 지우고 다시 빌드할 때 Swift 컴파일이
  거의 사라진다(2026-12-02 측정, CPU 104초 → 3.6초). 남은 시간은 문자열 카탈로그(25개 언어)·에셋·링크다 —
  ⚠️ 빌드를 더 줄이려고 `Shared/` 를 패키지로 쪼개도 이 몫은 줄지 않는다. 느린 식은
  `OTHER_SWIFT_FLAGS='$(inherited) -Xfrontend -warn-long-function-bodies=200'` 로 찾는다.

## 의존성
- **LeeoKit** (SPM, 3.23.0+ — 지금 3.50.0, 세 칸 사다리 `Ladder/` 가 3.23.0 에 들어왔다. 그 전 3.14.0+, 3.x 는 `legal`·`monetization` 선언이 필수. 3.14.0 에 새 5개 언어 번역): 공용 StoreKit 2 엔진(LeeoStore)·사용 리포터·원격 킬스위치(LeeoRemoteFlags)·MetricKit 크래시 진단(LeeoDiagnostics) 등 자체 공용 모듈. 킬스위치 플래그는 `Rereminder/Modules/RereminderFlags.swift`, Dashboard 수동 작업은 `docs/OPERATIONS_CHECKLIST.md` 참고
- **외부 분석 SDK 없음**: Firebase(2026-07)에 이어 TelemetryDeck(2026-08)도 제거했다.
  App ID 가 비어 있어 실제로 아무것도 보내지 않았고, 사용 통계는 CloudKit 허브가 이미 담당한다.
  이벤트는 `AnalyticsManager` → `ActivityReporter` 한 경로로만 나간다.

## CI / 린트
- **GitHub Actions** (`.github/workflows/ci.yml`): main/dev push·PR 시 iOS 시뮬레이터에서 유닛 테스트 실행 + SwiftLint
  - 주의: `CODE_SIGNING_ALLOWED=NO` 로 빌드하면 entitlements 가 빠져 CloudKit 초기화가 크래시하므로 사용 금지
- **SwiftLint** (`.swiftlint.yml`): 로컬에서 `swiftlint lint` 로 실행

## 릴리즈 프로세스
1. dev 브랜치에서 기능 개발 및 테스트
2. dev → main PR 생성 (모든 머지된 PR 목록 포함)
3. main 브랜치 머지 후 버전 태그 생성
4. App Store Connect에 빌드 업로드

### 릴리즈 노트 작성 규칙
⚠️ **스토어에 실제로 올라가는 글은 저장소 최상단 `RELEASE_NOTES.md` 다** — DeployBar 가 배포할 때
`## <버전>` 아래의 언어별 절(`### 앱스토어 (한국어)` · `### App Store (English)` ·
`### App Store (日本語)` · `### 앱스토어 (중국어 간체)` · `### 앱스토어 (중국어 번체)`)을
읽어 그대로 싣는다. **이 절이 비어 있으면 배포가 막힌다**(커밋 제목으로
초안을 만들려 하는데 그건 사용자용 문장이 아니다). 언어 목록은 `deploy.env` 의 `LOCALES` 다.

`docs/release-notes-<버전>-<언어>.md` 는 **언어마다 한 벌인 보관본**이다
(예: `release-notes-2.2.5-ko.md` · `-en.md` · `-ja.md` · `-zh-Hans.md` · `-zh-Hant.md`).
⚠️ 두 곳의 문구는 **같아야 한다** — 갈라지면 어느 쪽이 스토어에 나갔는지 나중에 알 수 없다.

- ⚠️ **지원하는 언어를 전부 쓴다.** 지금은 `ko`·`en`·`ja`·`zh-Hans`·`zh-Hant`·`de`·`fr`·`es`·`pt-BR`·`it` 열이다
  (`knownRegions` 와 `Localizable.xcstrings` 의 언어와 같다). 언어가 늘면 파일도 는다.
  한 언어라도 빠지면 그 지역 사용자는 App Store 에서 영어 원문을 보게 된다.
- ⚠️ **특수기호를 넣지 않는다.** App Store Connect 의 릴리즈 노트 칸은 **평문**이라
  `**굵게**` 는 별표가 그대로 보이고 `—`·`·`·`→`·`›` 같은 기호도 그대로 나간다.
  마침표와 쉼표만으로 쓴다.
- ⚠️ **최대한 간결하게.** 사용자는 이 칸을 스크롤하지 않는다. 한 항목은 한두 문장이고,
  **왜 그렇게 했는지는 길게 적지 않는다** — 그 설명은 이 문서(CLAUDE.md)의 몫이다.
- 한 릴리즈에 파일이 다섯 벌이므로 내용이 바뀌면 **다섯 벌을 함께** 고친다.
- ⚠️ 2.2.1 이하의 옛 노트는 **한 파일에 세 언어를 담은 옛 형식**이다(문단도 길다).
  그건 그대로 두고, 새로 쓰는 것만 이 규칙을 따른다.
- 길이 규칙: **한 줄에 한 문장, 3~5줄, 한 줄 40자 이내**(2.2.4 부터). 스토어 칸은 스크롤되지
  않으므로 첫 줄이 곧 그 릴리즈의 전부다.

## 문서 업데이트 규칙

### 이 문서를 업데이트해야 하는 경우
1. **새로운 주요 기능 추가**: 새 모듈, 매니저, 주요 컴포넌트 추가 시
2. **아키텍처 변경**: MVVM 구조, 데이터 플로우, 상태 관리 방식 변경 시
3. **프로젝트 구조 변경**: 새 디렉토리 추가, 파일 구조 재구성 시
4. **개발 워크플로우 변경**: 브랜치 전략, 커밋 규칙, PR 프로세스 변경 시
5. **의존성 추가/제거**: 새 라이브러리 추가 또는 제거 시
6. **빌드 환경 변경**: Xcode 버전, iOS 타겟, Swift 버전 변경 시

### 업데이트 방법
```bash
# 변경 사항이 있을 때마다 이 파일 수정 후 커밋
git add claude.md
git commit -m "docs: claude.md 업데이트 - [변경 내용 요약]"
```

## 버전 히스토리

### v2.3.6 (준비 중, 2.3.5 로 준비하던 것)
**세 칸 요금제**: 무료 · 기억(Plus) · Pro, 유료 칸마다 연 구독과 평생. 위 "가격 트림" 절.
- 새 상품: `plus.yearly` · `pro.yearly` · `pro.graduate`. 연 구독은 래치가 아니라 만료일 표식(`SubscriptionMark`)
- 언제나 평생 패스(`LeeoForeverPass`)가 Pro 를 연다. 구독 졸업 시트와 설정의 '평생으로 바꾸기'
- 페이월의 "한 번 구매, 평생 사용" · "구독료 없음" 문구를 고쳤다(이제 틀린 말)
- LeeoKit 3.23.0 이상. 릴리즈 노트: `docs/release-notes-2.3.6-<25개 언어>.md`
- ⚠️ 번호가 2.3.6 인 이유: 11/3 에 **2.3.5 빌드 28 이 App Store 의 "2.3.4" 버전으로 승인돼 나갔다.** 그래서 Apple 은 2.3.5 를
  승인된 번호로 보고 새 빌드를 받지 않는다(90062 · 90186). 세 칸 요금제와 무료 기간은 그 빌드에 이미 들어 있었다.

### v2.3.3 (2026-10-17)
**가격 트림** — 기억($2.99) · Pro($9.99) · 기억→Pro 차액($6.99). 위 "가격 트림" 절.
- 페이월이 들어온 자리의 트림을 앞에 세우고, 맨 위에 "지금까지 한 것" 한 줄. 기억을 산 직후에는 닫힌다
  (안 닫으면 같은 화면이 곧바로 $6.99 업그레이드를 권한다)
- 상품을 못 찾으면 다른 상품을 대신 사지 않는다(`purchasePrimary` 를 쓰지 않는다)
- **아이폰 듀오** 대응(위 "아이폰 듀오" 절). ⚠️ 이 버전은 Xcode 27.0 빌드라 듀오에서 펼친 배치가 **아직 켜지지 않는다**
- 세션 모드 알림 문구(`"도입 complete"`·`"Presentation complete"`)가 번역 없이 영어로 나가던 것 수정
- 페이월 비교표 기능 이름이 번역되지 않던 것 수정(`Text(String)` 은 번역하지 않는다)
- ⚠️ 상품 ID 가 늘어 LeeoStore 의 권한 캐시 키(상품 ID 해시)가 바뀌었다 — 업데이트 직후 `store.hasPro` 는
  그랜드파더링 사용자에게 false 다. 앱 판정(`isProUser`)은 Keychain 을 보므로 영향 없음
- 릴리즈 노트: `docs/release-notes-2.3.3-<24개 언어>.md`

### v2.3.1 (2026-10-05)
**"화면을 끄면 잠금 화면이 울리지 않는다" 제보** — 알림 권한이 꺼진 사람이 그걸 알 길이 없었다.
- 시작 전 권한 경고가 `useAlarmKit` 에 묶여 사실상 아무에게도 뜨지 않던 것 수정 + 콜드 런치 권한 상태 읽기
- 원 아래 알림 꺼짐 한 줄(`NotificationOffBanner`, 3일 주기) — 위 "알림 권한이 꺼져 있으면" 절
- 릴리즈 노트: `docs/release-notes-2.3.1-{ko,en,ja,zh-Hans,zh-Hant,de,fr,es,pt-BR,pt-PT,it}.md`

### v2.3.0 (2026-09-30)
**10개 언어** — 독일어·프랑스어·스페인어·포르투갈어(브라질)·이탈리아어 추가(위 "지원 언어는 10개다" 절).
- 앱 문구 551개 × 5개 언어, 앱 이름 카탈로그 세 타겟, 스토어 문구 `APPSTORE.md`, 릴리즈 노트 10벌
- 스크린샷을 스크립트로(`capture_screenshots.sh` + `ScreenshotScene` + `make_marketing_screenshots.py`), 언어별 40장
- 한국어 오역 다섯 개 수정(정지 버튼 등)
- 결제 완료 이벤트를 페이월 밖 결제까지 트랜잭션 단위로 세고, `flag.isPaid` 에서 평생 무료를 뺐다
- 릴리즈 노트: `docs/release-notes-2.3.0-{ko,en,ja,zh-Hans,zh-Hant,de,fr,es,pt-BR,it}.md`

### v2.2.9 (2026-09-28)
**한국어 앱에 "min" 이 그대로 나가던 자리를 걷었다.**
- 시간 길이 표기는 `TimeMapper.durationText`(시스템 `Duration.UnitsFormatStyle`) 하나로 한다.
  ⚠️ `"\(m)min"`·`"\(m)m"` 처럼 단위를 문자열로 붙이지 말 것 — 기록 목록·Live Activity 이름·
  구간 길이·워치 알림 버튼이 전부 이렇게 영어 단위를 달고 있었다
- 시드·자동 템플릿 이름은 **저장값은 영어 그대로, 화면에서 `Timer.displayName` 으로 번역**한다.
  저장값을 바꾸면 `LegacyFreeNotice.seedTemplateNames` 판정이 깨진다. 라벨 칩은 `displayLabel`
- 예비 알림·종료 토스트(`Timer.getPrealertMessage`/`getFinishMessage`)가 번역 없이 나가던 것 수정
- 릴리즈 노트: `docs/release-notes-2.2.9-{ko,en,ja,zh-Hans,zh-Hant}.md`

### v2.2.8 (2026-09-17)
**Pro 를 덜, 더 맞는 순간에 말한다.** 2.2.7 바로 다음 날 나가서 2.2.7 권유 지표는 하루치뿐이다 —
효과는 2.2.8 이전(2.2.6 이하) 코호트와 결제율·D30 잔존으로 견준다.

- **개편 전 무료 사용자에게 달라진 점 안내**(`LegacyFreeNotice` + `LegacyFreeNoticeView`) +
  개편 전에 만든 템플릿은 무료에서도 불러오기. 설정 > Pro 줄 아래 "달라진 점"으로 다시 연다
- **Pro 언급 예산**(`ProMention`): 설치당 3번·자리마다 1번·3일 간격·알아들으면 멈춤.
  다시 연 순간 한 줄은 7일 → 1번
- **손으로 다시 맞춘 순간** 한 줄(`reentry`) 신설
- **문구 실험**: 세션 모드 사용자 절반에게 세션을 앞세운 문구
- 의견 요청 알림창이 혜택 변경 안내 시트를 가려 **안내가 뜨지 않던 문제** 수정
- 창단 후원자 화면에서 **사실이 아닌 "가격 인상" 줄 제거**(ASC 가격이 바뀐 적 없음)
- ⚠️ **평생 무료가 재설치로 사라지던 문제 수정** — 자격을 Keychain 에도 남기고, 창단 후원자
  표식으로도 되살린다. 설정에 "Pro를 쓰고 있었는데 사라졌나요?" 줄 추가 (제보 2026-09-18)
- 통계 스펙 `docs/usage-spec.json` 에 "권유" 섹션(권유 → 결제 퍼널·문구 실험·예산)
- 릴리즈 노트: `docs/release-notes-2.2.8-{ko,en,ja,zh-Hans,zh-Hant}.md`

### v2.2.4 (2026-09-04)
**들어온 제보 셋을 따라간 릴리즈다 — 그중 둘은 이미 있는 기능이었다.**

- **끝나면 알람으로 울리기 (AlarmKit)**: *"소리를 크게 하고 끝에 반복시켜서, 꺼야만 쉬게
  하고 싶다"* 는 제보. ⚠️ 일반 알림음으로는 안 되는 요구다(사용자 알림 볼륨을 못 넘고
  무음·집중 모드에 막힌다) — 정식 경로는 AlarmKit 하나뿐이다. **기본값은 꺼짐**,
  UN 알림을 먼저 깔고 **예약이 성공한 뒤에야** 갈아탄다. 자세한 건 위 AlarmKit 절
- **다이얼 햅틱**(`Rereminder/Modules/Haptics.swift`): 이 앱의 조작은 링 위의 각도라
  손가락이 값을 덮는데, 앱 전체에 햅틱이 **하나도 없었다**. 각도가 아니라 **스냅된 값**이
  바뀔 때만 딸깍한다(각도에 걸면 초당 수십 번 울린다). 기본 켜짐, 끌 수 있다
- **"이런 것도 있어요"**(`FeatureIntroView`, 설정 > 알림 맨 앞 + Help): 제보 셋 중 둘이
  **이미 있는 기능**이었다. 안내이면서 동시에 설정이라, 읽은 자리에서 바로 켠다.
  ⚠️ 자동으로 띄우지 않는다 — 찾아오면 있는 자리
- **진동 모드가 조용하던 문제**: `sound = nil` 은 "진동으로"가 아니라 **"아무것도 없이"** 다.
  iOS 는 무음 파일(`Shared/Silence.wav`), 워치는 `.default`(워치는 자기 무음 모드가 가른다).
  되풀이 알림도 같은 값을 쓰므로 **되풀이를 켜 둬도 조용했다**. 종료 알림에
  `categoryIdentifier` 도 붙여, 첫 알림에서 바로 정지를 누를 수 있다
- **워치·맥 연결 칩**을 글자 없이 심볼로만 보여준다 + 새 문구의 번역 구멍을 메웠다
- 릴리즈 노트: `docs/release-notes-2.2.4-{ko,en,ja}.md`

### v2.2.3 (2026-09-02)
**"템플릿이 저장되지 않는다"는 제보를 따라가 보니 저장 자체가 깨져 있었다.** 원인 두 개:

- **SwiftData 스토어가 아예 로드되지 않았다** — `.modelContainer(for:)` 의 기본값이 CloudKit
  자동 동기화라, 피드백 허브용 iCloud 엔타이틀먼트(2026-07-19, `c86bc7a`)가 붙은 뒤로
  `Timer`·`TimerRecord` 가 CloudKit 스키마 규칙에 걸려 스토어가 통째로 열리지 않았다.
  **템플릿도 기록도 하나도 저장되지 않았고**, 화면에는 아무 오류도 뜨지 않았다
  → `RereminderApp.sharedModelContainer`(앱 그룹 경로 유지 + `cloudKitDatabase: .none`).
  자세한 건 위 "저장소 (SwiftData)" 절
- **무료 사용자의 템플릿이 지워지고 있었다** — "저장은 Pro"를 한도 0 으로 구현해서, 타이머를
  한 번 시작하면(`applyCurrentSettings` → `saveIfNeeded`) 정리 루프가 시드 템플릿까지 전부
  삭제했다. 판정을 `saveIfNeeded` 첫 줄로 올려 무료는 저장도 삭제도 하지 않는다
- 중복 판정을 맨 앞 하나가 아니라 **전체 템플릿** + 정규화된 오프셋 기준으로 바꿨다
  (순서만 다른 같은 설정이 매번 새 칩으로 쌓이던 문제)
- "저장됨" 토스트는 실제로 저장됐을 때만 뜬다(`saveIfNeeded` 가 결과를 돌려준다)
- 테스트 `RereminderTests/TemplateSaveTests.swift` 5개 추가 — 그중 하나는 **앱이 실제로 쓰는
  컨테이너**가 열리는지 보고, 메모리 폴백으로 떨어지지 않았는지까지 확인한다
- 릴리즈 노트: `docs/release-notes-2.2.3-{ko,en,ja}.md`

### v2.2.2 (2026-09-01)
⚠️ **원래 2.3.0 으로 준비하던 릴리즈다.** 코드는 그대로 두고 **번호만 2.2.2 로** 정했다.
그래서 아래에는 가격 축 개편(옛 2.3.0)과 워치 작업이 **한 릴리즈로** 들어 있고, 릴리즈 노트도
언어별로 `docs/release-notes-2.2.2-ko.md`·`-en.md`·`-ja.md` 세 벌이다
(옛 `release-notes-2.3.0.md` 는 여기 합치고 지웠다).
⚠️ 마지막 태그는 여전히 `v2.2.1` 이다 — 2.3.0 은 태그도 출시도 없이 main 까지만 갔다.

- **워치 스마트 스택 위젯**(`RereminderWatchWidget/`, 새 타겟 `RereminderWatchWidgetExtension`):
  손목에서 앱을 열지 않고 남은 시간·다음 알림을 본다. 워치 페이스 컴플리케이션 네 가족에도 붙는다.
  ⚠️ 아이폰 위젯을 아무리 고쳐도 손목에는 안 나온다 — 스마트 스택에는 워치 앱의 확장만 올라간다
  (그래서 지금까지 아예 목록에 없었다). 상태는 앱 그룹으로 넘긴다(`WatchTimerState`).
  **배포 전 앱 그룹 서명 준비 필요** — `docs/OPERATIONS_CHECKLIST.md` 5번
- **워치 실행 화면을 둥근 사각 링으로**(`RoundedRectRing`): 화면이 둥근 사각형인데 원을 그려
  네 모서리가 남았고, 40mm 에서는 **아래 버튼이 화면 밖으로 잘려** 있었다. 링을 테두리로
  밀어내고 가운데를 통째로 쓴다. `SectionInnerRing`(원형 이중 링)은 이제 쓰이지 않는다
- **확인할 때까지 알림**(`EscalatingAlert` + 설정 > 알림 > 타이머가 끝나면): 종료 알림을
  15/30/60초 간격으로 1·2·5분 동안 되풀이하고, 정지·다시 알림을 누르면 멈춘다.
  **기기 사이로 번지기** — 워치가 먼저, 30초 뒤 아이폰이 합류, **어디서 눌러도 전부 멈춘다**.
  기본값은 꺼짐. ⚠️ 알림 예약 64개 상한 때문에 `maxAlerts`(24) 로 뚜껑을 씌웠다
- **`AlertNotificationDelegate` 신설** — ⚠️ 2.2.2 까지 이 앱에는 iOS 알림 델리게이트가 **아예
  없었다.** 그래서 알림 버튼을 눌러도 앱에 아무것도 전달되지 않았다
- **버그 수정 셋**: ① 워치 cold launch 복원이 `start()` 로 `startDate` 를 덮어써 **타이머가
  처음부터 다시 시작**하던 문제(+ 복원 화면에서 정지를 눌러도 닫히지 않던 문제)
  ② 워치의 종료·예비 알림 문구가 영어 리터럴이라 되풀이를 켜면 첫 알림만 영어로 뜨던 문제
  ③ `"Time is up"` 의 한국어가 **"총 시간"** 으로 오역돼 있던 것(iOS `TimerAlertView` 도 같이 틀렸다)

- **파는 축을 "알림 개수"에서 "세션 운영"으로 옮겼다.** 예비 알림은 **무제한 무료**가 됐고
  (`freePrealertLimit`·`unlimitedPrealerts`·`PrealertGrace` 삭제 — 되살리지 말 것),
  Pro 가 파는 한 문장은 **"앱이 당신의 설정을 기억한다"**(`ProGate.canRememberSetup`)로 통일했다.
  기본 시계 앱 대신 설치될 이유 하나를 개수로 세면 무료 사용자가 쥔 것은 기능적으로 기본 타이머다
- **템플릿 개수 한도(3개)·체험(5+5) 삭제** — 저장·불러오기 자체가 Pro. 기억은 쌓여야 값이
  나오는데 체험이 끝나면 쌓인 것이 사라진다. 무료는 **콜드 런치에만** 다이얼이 기본값으로
  돌아오고(백그라운드 복귀는 아니다 — 그건 고장으로 읽힌다), 저장해 둔 템플릿은 잠긴 채로 남는다
- **"발표 모드" → "세션 모드"**(표시 문구만). 강사·퍼실리테이터가 주 사용자인데 그 이름을
  자기 것으로 읽지 않았다. ⚠️ 코드 식별자(`presentationMode`)는 지표 계약이라 그대로
- **창단 후원자**(`FoundingSupporter` + `FounderWelcomeView`/`FounderBadge`): 축이 바뀌고 가격이
  오르기 전에 산 사람에게 "앞으로 생기는 유료 기능은 전부 무료"를 약속한다. 경계는 출시 날짜
  상수가 아니라 **이 버전의 첫 실행 시각**(심사로 밀리는 것은 출시일이지 상수가 아니다).
  Keychain+UserDefaults 두 벌, 재설치·복원해도 자격이 살아 돌아온다. 테스트 20개
- **다음 자리 예약**(`NextOccasionReminder` + `NextOccasionSheet`): 학회 발표·분기 워크숍처럼
  주기가 긴 사용자는 `RepeatDetector`(주 단위)로 못 잡는다. 세션 완주 직후 날짜 하나만 받아
  **전날 저녁 19시**에 부른다. 잔소리 방지 네 겹, 테스트 11개
- **온보딩 상황 목록 재편**: 수업·워크숍 추가, **요리 제거**(시리를 이길 수 없는 싸움).
  돈을 내는 사람(발표자·강사·퍼실리테이터)을 맨 위 셋에 둔다
- **원 아래 영역을 하나의 묶음으로**: 조각마다 갖고 있던 여백을 걷고 간격·좌우 여백을
  `TimerMainView` 한 곳에서 준다. `DeviceLinkChips` 의 채운 캡슐 제거(화면에서 가장 눈에 띄는
  것이 "연결 안 됨"이었다), `TemplateQuickBar` 위계 정리(초기화=아이콘 원형, 저장=채운 캡슐)
- **지표**: 새 이벤트 `next_occasion_booked`·`founder_welcome_shown`(둘 다 payload 없음),
  새 스냅샷 키 `trial.presentation`·`flag.presentationTrialExtended`.
  옛 키(`trial.prealerts`·`alertLimitHits`·`graceGrants`)는 **늘지 않지만 이름을 재활용하지
  않고 남겨 둔다** — 재활용하면 예전 값과 합산돼 지표가 조용히 틀어진다.
  임계값(`heavyAlertThreshold` 3·`multiAlertThreshold` 2·`templateUserThreshold` 1)은 고정
- **l10n 수정**: 시간대 제안 문구가 **키에도 위치지정 서식**으로 적혀 있어 번역이 있는데도
  영어 원문이 나가던 문제(이 카탈로그의 규칙은 키=비위치지정, 값=위치지정)
- 테스트 240 → 289개(이번에 `RoundedRectRingTests` 9 · `EscalatingAlertTests` 12 ·
  `WatchTimerStateTests` 15 추가), 릴리즈 노트: `docs/release-notes-2.2.2-{ko,en,ja}.md`

### v2.2.1 (2026-08-23)
- **타이머 모양 선택 철회** — 2.2.0에서 넣은 원형 링/이중 링/구간 막대/접은 줄과 이중 링·원 밖
  버튼 바를 전부 걷어내고 **링 한 겹 + 원 안 버튼 + 원 아래 구간 카운트다운**(2.1.1 화면)으로
  되돌렸다. 같은 시간을 두 군데에 그리면 볼 때마다 어느 쪽이 무엇인지 고르게 된다
- **구간 목록에 길이 비례 막대**: 4분/8분/8분 → 폭 1:2:2, 오른쪽 정렬로 함께 줄어든다
  (`SectionCountdownList.trackWidth`/`fillRatio`, 테스트 7개)
- **대기 중 구간 길이**(`SectionLengthBar`): 걸기 전에도 각 구간이 몇 분인지 보인다
- **무료 알림 한도 1 → 2** + **막힌 자리에 하루 한 번 유예**(`PrealertGrace`) —
  가치를 경험하기 전에 벽을 만나면 결제가 아니라 이탈이 된다
- **반복 감지**(`RepeatDetector`): 같은 설정을 **서로 다른 날 2일 이상** 걸면 저장을 먼저 제안.
  한 설정에 한 번, 전체 3회 상한, 다른 안내에 양보
- **측정**: "알림이 실제로 울린 채로 끝까지 간 완주"(`alertedCompletions`)를 따로 세고,
  알림 개수 분포를 **결제 여부로 가른다**(`UsageInsights.PlanFilter`) — 무료 분포는 한도에
  눌린 값이라 그것만 보면 한도 판단이 통째로 틀어진다
- **라이브 액티비티 수정 둘**: ① 다이나믹 아일랜드 버튼이 **아무 일도 하지 않던 문제** —
  `LiveActivityIntent` 는 앱 프로세스에서 도는데 인텐트가 확장 타겟에만 있었다.
  ② 앱과 같은 색 체계(`SharedAccent` 로 테마 강조색 전달) + 카운트다운이 "8 minutes" 로
  뭉뚱그려지던 것을 `Text(timerInterval:countsDown:)` 로 교정
- **`LocalDay` 신설**: 날짜를 UTC 로 세면 한국에서는 **오전 9시에 하루가 바뀐다**
- 테스트 202 → 222개, 릴리즈 노트: `docs/release-notes-2.2.1.md` (ko/en/ja)

### v2.2.0 (2026-08-22)
- **타이머 모양 선택** (`TimerShape` + 설정 > 화면 > 타이머 모양): 원형 링 / 이중 링 / 구간 막대 /
  접은 줄(ㄹ자). 실루엣을 보고 고르고(`TimerShapeSilhouette`), 실행 중에는 **한 번에 하나만** 그린다
  (원 아래 보조 막대 자리는 없어지고 막대가 모양 중 하나가 됐다)
- **이중 링** (`SectionInnerRing`, iPhone·워치 공용): 바깥=전체, 안쪽=지금 구간.
  계산은 `TimerSections.progress` 하나. 60분 초과여도 이중 링에서는 '전체 한 바퀴' 좌표를 쓴다
- **가운데 두 줄**: 전체 남은 시간 + 지금 구간 남은 시간(구간 색 점). "Next 알림" 안내 박스는 제거
- **동작 줄** (`TimerActionBar`): 버튼을 원 밖으로. 채운 캡슐 + 글자, 테마 강조색
- **접은 줄** (`SnakeTimerView`) 신설, 막대·접은 줄에도 **알림 종** 표시
- **발표 구간 대본** (`sectionScripts` → `SectionScriptSheet` / `PresentationScriptPanel`):
  구간마다 할 말을 적고, 발표 중 그 구간 차례에 펼쳐진다
- **알림 문구를 알림 시트에서** 편집(설정 깊숙한 곳에만 있어 아무도 못 찾던 기능)
- **새 온보딩** (`OnboardingFlowView`): 용도 고르기 → **10초 체험**(길이와 무관, `OnboardingDemoTimer`)
  → 템플릿 저장 → 기기 안내. 끝나면 고른 설정이 다이얼에 올라가 있다. 옛 7장 안내·문구는 제거
- **통계(개발자)**: 주로 쓰는 알림 개수 히스토그램(`alertRuns.*`), 화면 전체를 차트로
  (`UsageChartViews` — 분포·퍼널·비율·나열·리텐션)
- 테스트 202개, 릴리즈 노트: `docs/release-notes-2.2.0.md` (ko/en/ja)


### v2.1.1 (2026-08-19)
- **Mac Catalyst 재활성화**: `SUPPORTS_MACCATALYST=YES`·`TARGETED_DEVICE_FAMILY="1,2"` 복구
  (2026-07-26 에 꺼져 있어 맥에 설치 자체가 불가능했다). App Clip 임베드에 `platformFilter = ios`
  를 달아 Catalyst 빌드 실패를 해결. 맥에서 실행·창 표시까지 확인
  → **App Store Connect 에 macOS 플랫폼 추가 + 별도 심사 필요, macOS 26 이상만 지원**
- **구간별 카운트다운 리스트** (`SectionCountdownList`): 실행 중 원 아래에 구간마다 한 줄.
  앞 구간이 줄어드는 동안 뒤 구간은 제자리에 서 있다가 경계를 지나면 줄기 시작한다.
  글자 색은 링의 구간 색과 같고, 지금 구간만 진하다 (테스트 3개)
- **연결 판정 수정**: 워치는 도달성(`isReachable`)이 아니라 **페어링 + 앱 설치**로 판단하고,
  맥은 심장박동 표시가 없어도 **타이머 동기화 스냅샷**을 증거로 본다 —
  "동기화는 되는데 연결 안 됨"이 뜨던 문제 (테스트 8개)
- **기기 연결 상태 칩** (`DeviceLinkChips`): 원 아래에 워치·맥 연결 상태.
  "있어요"라고 답한 기기만, 안 될 때만 글자를 붙인다. **대기 중에도 보인다**(걸기 전에 고쳐야 하니까)
- **연결 안내 화면** (`DeviceConnectionHelpView`): 칩이나 설정의 상태 줄을 누르면 지금 상태 +
  할 일(워치 4단계·맥 3단계) + "다시 확인" + 기기별 활용 안내로 이어진다
- **기기 종류를 SDK 조건으로 분리**: Catalyst 를 켜며 딸려온 iPad(`2`)가 iOS 빌드까지 번져
  업로드가 거부됐다(App Clip 기기 종류 불일치 → iPad 멀티태스킹 방향).
  iPad 를 지원할 계획이 없으므로 `TARGETED_DEVICE_FAMILY = 1` +
  `[sdk=macosx*] = "2,6"` 으로 갈라, **iOS 는 iPhone 전용·Mac 만 Catalyst** 로 유지
- **레거시 삭제**: `Clock.swift` / `ClockMarkers.swift` / `TimerRunningView.swift` (아무도 안 씀).
  종 노브 아래 깔려 있던 주황 작대기가 사라져, 알림이 울린 뒤 종이 흐려질 때 혼자 남던 직사각형도 없어짐
- **진행 중에도 링 구간 색 유지**: 타이머를 시작하면 단색(강조색)으로 바뀌던 링이 이제 알림으로
  나뉜 구간 색을 그대로 유지한다. 구간 번호 역매핑을 `TimerSections.ringSectionIndex`로 옮기고
  자리 번호 대신 "뒤에 남은 알림 수"로 계산 — 진행 중 색이 한 칸씩 밀리던 문제 방지(테스트 4개)
- **기기 연결 상태 심볼**: 설정 > 내 기기에서 "있어요"라고 한 기기에 연결 상태를 보여준다
  - 워치: `WatchConnectivityManager.linkStatus`(페어링 없음 / 워치에 앱 없음 / 닿지 않음 / 연결됨)
  - 맥: `DevicePresence` — 각 기기가 iCloud KVS에 5분마다 남기는 표시를 읽어 10분 안쪽이면 연결됨
- **기기 보유 질문** (`Rereminder/Modules/DeviceOwnership.swift`): 타이머가 실제로 돌기 시작한
  순간에 "Apple Watch를 쓰시나요?"를 한 번 묻고, 하루 뒤 "Mac을 쓰시나요?"를 묻는다
  - 답은 설정 > **내 기기** 섹션에 저장되고 거기서 바꿀 수 있다
  - **없다고 하면 그 기기 이야기는 질문도 안내도 다시 나오지 않는다**
  - 있다고 하면 그 자리에서 "이제 워치에서도 남은 시간을 확인하세요" 토스트,
    이후 그 기기에서 아직 안 써 봤으면 타이머를 걸 때 가끔(5회 간격, 최대 3회) 권한다
  - 페어링된 워치·Mac Catalyst 실행은 묻지 않고 확정, 워치에서 조작이 오면 사용까지 확정
  - 통계에도 `flag.ownsWatch`·`flag.ownsMac`(답한 설치만) + `device_ownership_answered` 이벤트
  - 시뮬레이터에서 질문 알림·안내 토스트 실제 노출 확인, 테스트 10개
- **통계를 결제 퍼널로 재편** — "지금 결제에 가까운 사람이 몇 명인가"에 답하도록.
  이 앱의 결제는 알림 개수로 갈리므로(무료 1개 → 5+5 체험 → 결제) 그 거리를 지표로 삼는다
  - 수집 추가(`UsageMetrics`): `alertsMax`(한 타이머 최대 알림 수)·`multiAlertRuns`·
    `alertLimitHits`(막힌 횟수)·`paywallViews`, `ActivityReporter`가 `trial.prealerts`·
    `flag.prealertTrialExtended`(체험 상태)를 스냅샷에 실어 보낸다
    (`metrics`는 JSON 한 필드라 CloudKit 스키마 배포 불필요)
  - `AnalyticsManager.timerStarted`에 `alertCount` 추가 (TimerEngine이 실제 알림 수를 넘긴다)
  - `UsageInsights` 신설 함수: `profiles`(설치별 결제 근접도)·`paymentFunnel`(6칸, 스냅샷 기준)·
    `purchaseReadiness`·`hotLeads`·`alertDemandDistribution`·`segmentCounts` — 테스트 9개 추가
  - `UsageStatsView`에 "결제 준비도(지금)"·"결제 퍼널(지금 상태)"·"알림 개수 수요"·"사용자 구분"
    섹션 추가, 기존 이벤트 퍼널은 "결제 이벤트(기간 누적)"으로 이름을 갈라 뜻이 섞이지 않게 함
  - **`UserSegmentListView` 신설**: 설치를 구분별로 한 명씩 보는 명단(익명 ID 앞 8자리,
    알림 최대 개수·막힌 횟수·남은 체험·마지막 활동)

### v2.1.0 (2026-08-16)
- **LeeoKit 2.9.0 상향**: `UsageEvent`에 `occurredAt`·`installID`가 실린다
  (⚠️ 배포 전 CloudKit 스키마 배포 필수 — `docs/OPERATIONS_CHECKLIST.md` 3번)
- **로컬 카운터 도입** (`Shared/Modules/UsageMetrics.swift`): 이벤트 쓰로틀(6시간) 때문에
  셀 수 없던 "몇 번 했나"를 기기에서 세어 스냅샷 `metrics`로 보낸다
  (완주 횟수·관리한 시간·템플릿/발표/워치 사용·알림 권한 플래그)
- **ActivityReporter 확장**: 이름당 쓰로틀, `app_open`(20시간, 화면이 실제로 뜨는 경로에서만),
  이벤트 스트림 조회(커서 3,000건)·이름별 집계·기간별 추이
- **UsageInsights 신설**: 활성화/온보딩/결제 퍼널, 주간 코호트 리텐션, 완주 횟수 분포,
  기능 채택률 — 전부 순수 함수 + 유닛 테스트 12개
- **통계 대시보드 자체 구현** (`Rereminder/Views/UsageStatsView.swift`): LeeoKit 기본 화면 대신
  이 앱의 판단 지표(완주율·0회 사용자·알림 권한 허용률)를 보여주고, 피드백 인박스로 이어진다.
  기간별 추이 차트(일·주·월·연, 좌우 스크롤·탭 값 읽기)는 `Views/Components/UsageTrendChartView.swift`
- **의견 요청 도입** (`Rereminder/Modules/FeedbackNudge.swift`): 설정 안에 숨은 피드백 버튼을
  스스로 찾아오는 사용자는 드물다 — 앱이 먼저 묻고, 노출·수락을 이벤트로 남겨 통계 화면의
  "의견 요청 수락률"로 확인한다 (테스트 4개)
- **현지화 위생**: 동적 키 41건을 `extractionState: manual`로 전환 — 빌드마다 stale로 찍혀
  predeploy 게이트를 막던 문제 해소
- **문서**: `docs/USAGE_STATS_HUB.md` 신설(수집 항목·집계 설계·스키마 배포 순서),
  `docs/FEEDBACK_CLOUDKIT.md`에 피드백 유입 경로 3가지 정리
- **다이얼**: 알림을 경계로 구간 색 상시 분할, 60분 초과 시 두 줄 링(바깥=첫 바퀴)
- **알림 칩**: 켜 둔 알림을 맨 앞으로 정렬
- **발표 구간 이름 편집**: 빈 곳 탭으로 키보드 내림(contentShape 누락 수정), 편집 카드 자동 스크롤
- **버그**: 60분 초과 시간을 수동 입력으로 줄일 수 없던 문제(분 휠 0~60 고정) 수정
- **정리**: TelemetryDeck 제거(외부 SDK 0개), 시간 표기·구간 계산·알림 게이트 중복 제거,
  죽은 코드 삭제(TimerSetupView 등), 발표 구간 목록을 별도 뷰로 분리, 테스트 118개
- 릴리즈 노트: `docs/release-notes-2.1.0.md` (ko/en/ja)

### v2.0.4 (2026-08-02)
- **서비스 성숙도 강화 (클립키보드 수준 정렬)**
  - LeeoKit 2.7.0 상향: 원격 킬스위치(LeeoRemoteFlags — usageReporting/diagnostics/cloudSync) + MetricKit 크래시 진단(LeeoDiagnostics) 통합
  - 분석 활성화: AnalyticsManager.eventSink → 익명 사용 허브(CloudKit) 전송 결선, 온보딩(shown/completed/skipped)·프리셋(saved/used) 퍼널 이벤트 추가
  - 리뷰 레거시 정리: ReviewRequestManager 죽은 정책 코드 제거(만족도 게이트가 단독 담당)
  - CI/배포 게이트: scripts/predeploy.sh(다국어 검사 + 전체 테스트) 단일 게이트를 CI·fastlane 공용으로 도입
  - 버전 관리 단일화: xcconfig 단일 소스(타겟 하드코딩 제거) — 이후 2.0.5에서 `Config/Version.xcconfig`로 정착
  - 현지화 위생: stale 키 72건 제거, 알림 권한 상태 오역 수정, 타이머 적용 토스트 현지화(ko/ja)


### v1.0.6 (2026-01-28)
- **중앙 집중식 버전 관리 시스템 도입**
  - Version.xcconfig로 모든 타겟의 버전 통합 관리
  - 버전 업데이트 스크립트 (update_version.sh) 추가
  - 수동으로 여러 곳을 수정할 필요 없이 한 번에 관리
  - Config/README.md에 상세 가이드 포함

### v1.0.6 (2026-01-28)
- **Live Activity 실시간 타이머 구현**
  - ContentState에 endDate 필드 추가하여 시스템이 자동으로 카운트다운
  - Text.timer 스타일 적용으로 실시간 업데이트 구현
  - 일시정지 시 정적 표시, 실행 중 자동 카운트다운 표시
  - 업데이트 빈도 최적화 (상태 변경 시에만 업데이트)

- **Live Activity UI 최적화**
  - 타이머 폰트 크기 조정 (40 → 28~32)으로 긴 숫자 잘림 방지
  - 타이머 이름: "dummy time setting" → 시간 기반 자동 생성 (예: "10분", "1시간 30분")
  - 타이머 이름 폰트 크기 축소 및 minimumScaleFactor 적용
  - 버튼 UI 간소화: 텍스트 제거, 아이콘만 표시 (공간 절약, 국제화 용이)
  - 버튼 크기 통일: 40x32 고정, 균일한 레이아웃
  - 버튼 간격 조정 (8 → 6)으로 공간 효율성 향상

- **앱스토어 리뷰 요청 시스템 구현**
  - ReviewRequestManager 추가로 Apple 가이드라인 준수
  - 타이머 5회 완료 시 자동으로 네이티브 리뷰 팝업 표시
  - 90일마다 최대 1회만 자동 요청 (사용자 경험 보호)
  - 사용자가 원할 때 직접 리뷰 작성 가능 (설정 화면)
  - 테스트 모드에서 완료 횟수 디버그 정보 표시

- **신규 파일**:
  - `Shared/Modules/ReviewRequestManager.swift`: 리뷰 요청 관리 로직

- **수정 파일**:
  - `Shared/Models/TimerActivityAttributes.swift`: endDate 추가
  - `RereminderAlarm/RereminderAlarmLiveActivity.swift`: 실시간 타이머, UI 최적화, 버튼 간소화
  - `Rereminder/ViewModels/TimerViewModel.swift`: Live Activity endDate 처리, 리뷰 요청 체크
  - `Rereminder/ViewModels/TimerScreenViewModel.swift`: 타이머 이름 자동 생성 로직
  - `Rereminder/ViewModels/NoticeSettingView.swift`: 리뷰 관련 버튼 개선 및 디버그 정보 추가

### v1.0.5 (2026-01-28)
- 초기 claude.md 문서 작성
- 프로젝트 구조 및 워크플로우 문서화
- 개발 가이드라인 정립

---

**최종 업데이트**: 2026-09-08
**문서 버전**: 2.2.5
**작성자**: Claude AI Assistant
