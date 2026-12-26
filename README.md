<a name="readme-top"></a>

# <img src="docs/icon.png" width="44" alt=""> MacDockDots

MacDockDots는 Dock에서 **지금 쓰는 앱**과 **다른 실행 앱**을 구분해 주는 macOS 메뉴 막대 앱입니다. 기본 스타일에서는 활성 앱 아래에 막대가, 다른 실행 앱 아래에 점이 표시됩니다. 여섯 가지 스타일마다 앱 전환 효과가 다르며, 색상은 배경에 맞추거나 직접 고를 수 있습니다.

MacDockDots is a macOS menu bar app that highlights the active app in your Dock. The Standard style shows a bar under the active app and dots under other running apps. Each of the six styles has its own transition. Let the colors adapt to the background or choose your own.

**[MacDockDots 다운로드 / Download](https://github.com/jsk9943/MacDockDot/releases/latest)** · Apple Silicon · macOS 15.2+

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/preview.png">
  <img src="docs/preview.gif" alt="활성 앱이 바뀔 때 기본, 클래식, 미니멀, 네온, 링, 다이아몬드 스타일의 Dock 표시 변화 / Dock indicators switching between apps in all six styles — Standard, Classic, Minimal, Neon, Ring and Diamond" width="580">
</picture>

<details>
<summary><strong>한국어 사용 설명서</strong></summary>

[설치](#설치-방법) · [업데이트](#업데이트-및-재설치) · [표시 설정](#표시-설정) · [자동 실행](#로그인-시-자동-실행) · [언어 변경](#언어와-앱-정보) · [문제 해결](#문제가-있을-때) · [제거](#초기화-및-제거)

## 설치 방법

Apple Silicon(M 시리즈) Mac에서 macOS 15.2 이상을 사용해야 합니다.

1. [최신 버전 다운로드](https://github.com/jsk9943/MacDockDot/releases/latest) 페이지 아래 **Assets**에서 이름이 `-arm64.dmg`로 끝나는 파일을 받아 엽니다.
2. **MacDockDots.app**을 **Applications(응용 프로그램)** 폴더로 끌어 놓으세요. 복사가 끝나면 Finder에서 설치 디스크를 추출합니다.
3. **응용 프로그램**에서 **MacDockDots**를 열고 색상 모드를 선택하세요.

| 색상 모드 | 표시 방식 | 필요한 권한 |
| --- | --- | --- |
| **자동 대비** (기본값) | 배경 밝기에 따라 흰색 또는 검은색으로 표시 | Dock 접근, 화면 기록 |
| **수동 색상 · 화면 기록 없이** | 활성 앱과 다른 실행 앱에 원하는 색상을 지정 | Dock 접근만 |

**Dock 접근 설정 열기**를 눌러 시스템 설정에서 MacDockDots를 허용하세요. **자동 대비**를 선택했다면 **화면 기록 설정 열기**도 눌러 화면 기록을 허용하세요. macOS가 요청하면 앱을 종료한 뒤 다시 여세요.

설정이 끝나면 화면 위쪽 **메뉴 막대**에서 MacDockDots 아이콘을 찾으세요. MacDockDots 자체는 Dock에 표시되지 않습니다.

<details>
<summary><strong>처음 실행할 때 보안 경고가 나타나는 경우</strong></summary>

MacDockDots는 Apple 공증을 받지 않아 macOS가 처음 실행할 때 개발자를 확인할 수 없다는 경고를 표시할 수 있습니다.

- 다운로드한 파일의 출처를 확인하세요. 앱을 신뢰하는 경우에만 **시스템 설정 → 개인정보 보호 및 보안 → 그래도 열기**를 선택하세요.
- 악성 소프트웨어가 감지되었거나 파일이 손상되었다는 경고가 뜨면 실행을 중단하세요. [Apple의 Mac 앱 보안 안내](https://support.apple.com/ko-kr/102445)

</details>

<details>
<summary><strong>권한 설정 화면과 목록에 앱이 없을 때의 해결 방법</strong></summary>

메뉴 막대에서 **MacDockDots → 권한 확인…**을 열면 안내를 다시 볼 수 있습니다. 파란 테두리와 포인터는 예시입니다. 실제 권한은 **시스템 설정**에서 변경하세요.

| 1. Dock 접근 | 2. 화면 기록 (자동 대비만) |
| --- | --- |
| <img src="docs/dock-access.png" alt="Dock 접근 설정 열기 버튼과 MacDockDots 스위치 예시" width="310"> | <img src="docs/screen-recording.png" alt="화면 기록 설정 안내" width="310"> |
| macOS 버전에 따라 **손쉬운 사용** 또는 **시스템 및 앱 보호 기능 오버라이드**에서 허용합니다. | **화면 및 시스템 오디오 녹음**에서 화면 기록을 켜세요. 오디오만 허용하면 밝기를 읽을 수 없습니다. |

**목록에 MacDockDots가 없으면** 권한에 따라 다음과 같이 추가하세요.

- **Dock 접근** — 목록 아래 **+**를 누르세요. 메뉴가 열리면 최근 요청에서 MacDockDots를 선택하세요. 목록에 추가되지 않으면 **+ → 앱 선택…**을 누르세요. 파일 선택 창에서는 **응용 프로그램** 폴더의 MacDockDots를 선택하세요.
- **화면 기록** — **화면 및 시스템 오디오 녹음**에서 위쪽 **+**를 눌러 MacDockDots를 추가하세요. 아래쪽 **+**는 시스템 오디오만 허용합니다.

같은 이름의 앱이 여러 곳에 있으면 안내창의 **도움말 → Finder에서 앱 보기**로 실행 중인 앱을 확인하세요. 경로로 직접 찾으려면 **목록에 없을 때 → MacDockDots 경로 복사**를 선택하세요. 파일 선택 창에서 **⇧⌘G**를 누르고 경로를 붙여 넣은 뒤 Return을 누르세요.

허용한 뒤에도 다음 단계로 넘어가지 않으면 **도움말 → 앱 다시 실행**을 누르세요. 문제가 계속되면 [권한 복구 방법](#이전-권한-등록이-남아-있을-때)을 확인하세요.

</details>

**화면 기록 권한은 왜 필요한가요?** 자동 대비는 Dock 아이콘 아래의 좁은 영역에서 밝기를 측정합니다. 화면 기록 권한 자체는 전체 화면에 대한 접근을 허용합니다. MacDockDots는 화면 이미지와 실행 앱 목록을 Mac 안에서만 처리하며 저장하거나 전송하지 않습니다. 수동 색상에서는 화면을 캡처하지 않습니다. [개인정보 처리방침](PRIVACY.md)

## 업데이트 및 재설치

### 업데이트 후 설정과 권한

기존 표시 설정은 유지됩니다. **점과 막대가 정상적으로 보이면 따로 할 일이 없습니다.** 최초 설정을 마친 뒤에는 Mac을 재시동해도 권한 안내창이 자동으로 열리지 않습니다.

메뉴 막대에 경고 삼각형이 보이면 **MacDockDots → 권한 확인…**을 열고 현재 색상 모드에 필요한 권한을 확인하세요. 권한을 복구하면 경고가 사라지고 표시가 다시 시작됩니다. 이미 허용했는데 점이 보이지 않으면 [권한 복구 방법](#이전-권한-등록이-남아-있을-때)을 확인하세요.

### 업데이트 확인과 자동 설치

메뉴 막대에서 **MacDockDots → 업데이트 확인…**을 누르세요. **인디케이터 설정… → 업데이트**에서는 아래 두 옵션을 켤 수 있습니다. 처음에는 둘 다 꺼져 있습니다.

| 옵션 | 켜면 어떻게 되나요? |
| --- | --- |
| **자동으로 업데이트 확인** | 앱이 실행 중일 때 하루에 한 번 새 버전을 확인합니다. 메뉴 막대에 다운로드 화살표가 보이면 메뉴에서 새 버전을 확인하세요. |
| **자동으로 다운로드 및 설치** | 새 버전을 미리 받아 앱을 종료할 때 설치합니다. macOS가 승인을 요청할 수 있습니다. 자동 확인을 끄면 자동 설치도 꺼집니다. |

**업데이트 내역**을 누르면 인터넷 연결 없이도 버전별 변경 사항을 볼 수 있습니다. 이전 버전은 제목을 눌러 펼치세요.

<img src="docs/updates.png" alt="업데이트 내역, 지금 확인, 자동 확인과 설치 옵션이 있는 업데이트 탭" width="520">

### 직접 교체 또는 재설치

앱에 업데이트 메뉴가 없다면 [최신 버전](https://github.com/jsk9943/MacDockDot/releases/latest)을 받아 직접 교체하세요.

1. **MacDockDots → 재설치 및 제거… → 설정 유지하고 종료**를 선택하면 표시 설정을 백업합니다. 이 메뉴가 없는 버전은 앱을 종료하세요.
2. 새 DMG를 열고 **응용 프로그램** 폴더의 기존 앱을 새 앱으로 대치하세요.
3. 새 앱을 열면 기존 설정을 유지하고 누락된 표시 설정만 백업에서 복원합니다. 로그인 시 자동 실행과 권한 상태는 별도로 확인하세요.

## 표시 설정

메뉴 막대에서 **MacDockDots → 인디케이터 설정…**을 여세요. 미리보기에서 아이콘을 클릭하면 활성 앱 표시가 이동합니다. 해와 달 버튼으로 밝은 배경과 어두운 배경을 비교할 수 있습니다. 실제 앱이나 Mac의 화면 모드는 바뀌지 않습니다.

<img src="docs/manual-colors.png" alt="활성 앱 전환 애니메이션 스위치와 활성 앱 및 백그라운드 앱의 색상 설정이 있는 디자인 탭" width="520">

### 활성 앱 전환 애니메이션

**디자인**에서 스타일을 고르고 미리보기의 아이콘을 번갈아 눌러 보세요. 실제 Dock에서도 아이콘을 클릭하거나 ⌘Tab으로 앱을 전환하면 같은 효과가 0.16초 동안 나타납니다.

| 스타일 | 앱을 전환할 때 |
| --- | --- |
| 기본 | 이전 앱의 막대가 점으로 줄어들고 새 앱의 점은 양쪽으로 늘어나 막대가 됩니다. |
| 클래식 | 이전 앱의 점은 살짝 작아지고 새 앱의 점은 커졌다가 원래 크기로 돌아옵니다. |
| 미니멀 | 이전 앱의 선은 짧고 가늘어지고 새 앱의 선은 길고 굵어집니다. |
| 네온 | 이전 앱의 빛은 잦아들고 새 앱의 점 주위로 빛이 잠깐 퍼집니다. |
| 링 | 이전 링의 가운데 점이 사라지고 새 링의 가운데 점이 커지며 나타납니다. |
| 다이아몬드 | 이전 다이아몬드의 가운데가 비고 새 다이아몬드의 안쪽이 채워집니다. |

**디자인 → 활성 앱 전환 애니메이션**은 기본으로 켜져 있습니다. 스위치를 끄면 모든 스타일에서 즉시 전환됩니다. macOS의 **동작 줄이기**를 켜면 스위치가 비활성화되고 저장한 선택은 유지됩니다.

### 색상 모드

- **디자인 → 자동 대비 → 대비 기준**에서 **Dock 전체**를 선택하면 모든 표시가 같은 색을 사용합니다. 배경이 부분마다 다르면 **아이콘별**을 선택하세요. 활성 앱에는 **직접 선택**한 색이나 **macOS 강조색**을 쓸 수도 있습니다.
- **디자인 → 수동 색상**에서 활성 앱과 백그라운드 앱의 **색상 변경…**을 누르세요. 활성 앱은 **직접 선택**으로 바꾸면 버튼이 보입니다. 이전에 허용한 화면 기록 권한은 시스템 설정에서 직접 해제할 수 있습니다.

### 스타일과 크기

**디자인**에서 테두리를 켜거나 끌 수 있습니다. **세부 조절**에서 바꾼 값은 Dock에 바로 적용되고 자동 저장됩니다.

| 조절 항목 | 사용 방법 |
| --- | --- |
| 색상 대비 / 불투명도 | 자동 대비에서는 대비를, 수동 색상에서는 불투명도를 조절합니다. 0%이면 표시가 사라집니다. 백그라운드 앱에만 절반을 적용할 수도 있습니다. |
| 점 크기 | 3~10pt에서 0.5pt씩 조절합니다. 막대의 두께도 함께 바뀝니다. |
| 막대 길이 | 기본과 미니멀 스타일에서 최대 20pt까지 조절합니다. ↺를 누르면 점 크기의 두 배로 돌아갑니다. |
| 점 위치 | 오른쪽으로 옮길수록 아이콘에 가까워집니다. ↺를 누르면 자동 위치로 돌아갑니다. |

## 로그인 시 자동 실행

**인디케이터 설정… → 일반 → 로그인 시 자동 실행**을 켜세요. **승인 필요…**가 표시되면 해당 버튼을 눌러 **시스템 설정 → 일반 → 로그인 항목 및 확장 프로그램**에서 MacDockDots를 허용하세요.

등록이 안 되면 **로그인 시 열기** 목록에서 MacDockDots를 우클릭하고 **Finder에서 보기**로 위치를 확인하세요. 이전 사본으로 확인된 항목만 **−**로 제거한 뒤 **응용 프로그램**에 설치된 앱에서 자동 실행을 다시 켜세요.

## 언어와 앱 정보

기본 언어는 한국어입니다. 첫 실행 때 권한 안내창 위쪽에서 **English**를 선택하거나 **인디케이터 설정… → 일반 → 언어**에서 언제든 바꿀 수 있습니다.

메뉴 막대에서 **MacDockDots 정보**를 열면 설치된 버전과 업데이트 내역을 확인하고 버그를 제보할 수 있습니다.

<img src="docs/about.png" alt="업데이트 내역, 업데이트 확인, 버그 제보 버튼이 있는 MacDockDots 정보 창" width="330">

## 문제가 있을 때

| 증상 | 확인할 내용 |
| --- | --- |
| 메뉴 막대 아이콘이 안 보여요 | **응용 프로그램**에서 MacDockDots를 다시 여세요. 메뉴 막대에 아이콘이 많으면 일부가 가려질 수 있습니다. |
| 경고 삼각형이 보여요 | **MacDockDots → 권한 확인…**에서 현재 모드에 필요한 권한을 확인하세요. |
| 점이 보이지 않아요 | 일시 정지 상태라면 **다시 시작**을 누르고, 대비나 불투명도를 0%보다 높게 설정하세요. |
| 점이 두 개로 보여요 | 수동 색상에서는 **시스템 설정 → 데스크탑 및 Dock → 열려 있는 응용 프로그램에 대한 표시기 보기**를 끄세요. 기본 점을 다시 쓰려면 이 옵션을 켜세요. |
| 위치가 어긋나거나 잔상이 남아요 | **세부 조절 → 점 위치** 옆의 ↺를 누르세요. 마우스를 Dock에서 뗀 뒤 **MacDockDots → 위치 다시 감지**를 선택하세요. |
| 활성 앱의 막대가 안 보여요 | **기본** 스타일을 선택하고 Dock에 보이는 두 앱을 번갈아 열어 보세요. 활성 앱을 구분할 수 없을 때는 점만 표시됩니다. |
| 업데이트 확인에 실패해요 | 인터넷 연결을 확인하세요. 문제가 계속되면 [최신 버전](https://github.com/jsk9943/MacDockDot/releases/latest)을 직접 받을 수 있습니다. |

### 이전 권한 등록이 남아 있을 때

시스템 설정에서 이미 허용했는데 앱이 **미허용**으로 표시할 때만 아래 순서로 진행하세요.

1. **MacDockDots → 권한 확인… → 도움말 → 앱 다시 실행**을 선택하세요.
2. 그대로라면 **권한 확인… → 도움말 → 권한 등록 복구…**에서 문제가 있는 권한만 선택하세요. MacDockDots의 해당 권한 등록만 초기화되며 표시 설정은 유지됩니다.
3. macOS에서 권한을 다시 허용하고 요청 시 앱을 다시 여세요. 여전히 인식되지 않으면 **도움말 → Finder에서 앱 보기**로 실행 중인 앱을 확인한 뒤 시스템 설정의 해당 목록에서 MacDockDots만 제거하고 다시 추가하세요.

### Dock이 접근을 거부하는 경우

일부 macOS 버전에서는 **앱 선택**으로 Dock만 허용해도 실제 아이콘 목록을 읽지 못할 수 있습니다. 이 경우 두 색상 모드 모두 작동하지 않습니다.

**시스템 설정 → 개인정보 보호 및 보안 → 시스템 및 앱 보호 기능 오버라이드**에서 MacDockDots의 접근 범위를 확인하세요. 전체 제어를 허용하면 Mac과 다른 앱까지 제어할 수 있습니다. [Apple의 권한 설명](https://support.apple.com/ko-kr/149699)을 읽고 신뢰하는 경우에만 허용하세요. 전체 디스크 접근 권한은 필요하지 않습니다.

문제가 계속되면 [버그 제보](https://github.com/jsk9943/MacDockDot/issues)에 macOS 버전, MacDockDots 버전, 사용 중인 색상 모드와 증상을 알려 주세요.

## 초기화 및 제거

- 표시를 잠시 끄려면 메뉴 막대에서 **일시 정지**를 선택하세요. **다시 시작**을 누르면 표시가 돌아옵니다.
- 디자인만 초기화하려면 **인디케이터 설정… → 기본값 복원**을 누르세요. 언어, 색상 모드와 로그인 설정은 유지됩니다.
- 앱을 삭제하려면 **재설치 및 제거… → 설정 초기화 후 종료…**를 선택하세요. 로그인 항목, 저장한 설정과 백업이 삭제됩니다. Finder에서 선택된 앱을 휴지통으로 옮기고 필요하면 시스템 설정에서 MacDockDots의 권한도 제거하세요.

[↑ 맨 위로](#readme-top)

</details>

<details>
<summary><strong>English guide</strong></summary>

[Install](#install) · [Updates](#updates-and-reinstallation) · [Customize](#customize-the-indicators) · [Open at Login](#open-at-login) · [Language](#language-and-about) · [Troubleshooting](#troubleshooting) · [Uninstall](#pause-reset-or-remove)

## Install

Requires an Apple Silicon (M-series) Mac running macOS 15.2 or later.

1. Open the [latest release](https://github.com/jsk9943/MacDockDot/releases/latest). Under **Assets**, download and open the file ending in `-arm64.dmg`.
2. Drag **MacDockDots.app** to **Applications**. When copying finishes, eject the disk image in Finder.
3. Open **MacDockDots** from **Applications**. Select **English** at the top of the permissions window, then choose a color mode.

| Color mode | How it works | Permissions |
| --- | --- | --- |
| **Auto Contrast** (default) | Switches between black and white to suit the background | Dock access and Screen Recording |
| **Manual · No Screen Recording** | Lets you pick separate colors for the active app and other running apps | Dock access only |

Click **Open Dock Access Settings** and allow MacDockDots in System Settings. For **Auto Contrast**, also click **Open Screen Recording Settings** and allow screen access. Quit and reopen the app if macOS asks.

Once setup is complete, look for MacDockDots in the **menu bar** at the top of the screen. The app has no Dock icon of its own.

<details>
<summary><strong>If macOS blocks the first launch</strong></summary>

Apple hasn’t notarized MacDockDots, so macOS may warn that it can’t verify the developer.

- Check where you downloaded the file. Only if you trust the app, choose **System Settings → Privacy & Security → Open Anyway**.
- Stop if macOS reports malware or a damaged file. See [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445).

</details>

<details>
<summary><strong>Permission screenshots and what to do if the app is missing from the list</strong></summary>

Choose **MacDockDots → Check Permissions…** in the menu bar to reopen the guide. The blue outline and pointer are examples. Make your changes in **System Settings**.

| 1. Dock access | 2. Screen Recording (Auto Contrast only) |
| --- | --- |
| <img src="docs/dock-access.en.png" alt="Dock access settings and example MacDockDots switch" width="310"> | <img src="docs/screen-recording.en.png" alt="Screen Recording setup" width="310"> |
| Look for **Accessibility** or **System & App Protection Overrides**, depending on your macOS version. | Enable screen access under **Screen & System Audio Recording**. Audio-only access can’t measure brightness. |

**If MacDockDots is missing from the list**, add it under the permission you’re setting up.

- **Dock access** — Click **+** below the list. If a menu opens, select MacDockDots under recent requests. If it’s still missing, choose **+ → Choose App…**. In the file picker, select MacDockDots from **Applications**.
- **Screen Recording** — Use the upper **+** under **Screen & System Audio Recording** to add MacDockDots. The lower **+** grants access to system audio only.

If you have several copies, choose **Help → Show App in Finder** in the guide to locate the running copy. To select it by path, choose **App Missing? → Copy MacDockDots Path**, press **⇧⌘G** in the file picker, paste the path and press Return.

If the guide doesn’t advance after you grant access, choose **Help → Relaunch App**. If you’re still stuck, see [Repair a stale permission](#repair-a-stale-permission).

</details>

**Why does Auto Contrast need Screen Recording?** The permission allows access to the full screen. MacDockDots samples brightness in a narrow strip along the Dock. Screen images and lists of running apps stay in memory on your Mac. The app never saves or sends them. Manual Colors skips screen capture. [Privacy Policy](PRIVACY.en.md)

## Updates and reinstallation

### Settings and permissions after an update

Your display settings carry over. **If the dots and bar look right, you’re all set.** Once you finish setup, restarting your Mac won’t reopen the permissions guide.

If you see a warning triangle in the menu bar, choose **MacDockDots → Check Permissions…** to review the permissions for your color mode. The indicators return and the warning clears when you restore access. If you already granted access but the dots are missing, see [Repair a stale permission](#repair-a-stale-permission).

### Check for updates and enable automatic installation

Choose **MacDockDots → Check for Updates…** in the menu bar. Under **Indicator Settings… → Updates**, you’ll find two options. Both are off by default.

| Option | What happens when enabled |
| --- | --- |
| **Automatically check for updates** | Checks for a new version about once a day while the app runs. A download arrow in the menu bar means an update is available. |
| **Automatically download and install** | Downloads the update in advance and installs it when you quit. macOS may ask for approval. Turning off automatic checks also turns off automatic installation. |

Select **Release Notes** to see what changed in each version, even when you’re offline. Click an older version to expand its entry.

<img src="docs/updates.en.png" alt="Updates tab with Release Notes, Check Now and automatic update options" width="520">

### Replace or reinstall manually

If your version has no update menu, download the [latest release](https://github.com/jsk9943/MacDockDot/releases/latest) and replace the app manually.

1. Choose **MacDockDots → Reinstall or Remove… → Keep Settings and Quit** to back up your display settings. If this menu is unavailable, quit the app.
2. Open the new DMG and replace the existing app in **Applications**.
3. Open the new copy. It keeps existing settings and restores missing display preferences from the backup. Check Open at Login and permissions separately.

## Customize the indicators

Open **MacDockDots → Indicator Settings…** in the menu bar. Click an icon in the preview to move the active indicator. Use the sun and moon to compare backgrounds. The preview leaves your actual apps and system appearance unchanged.

<img src="docs/manual-colors.en.png" alt="Design tab with Animate App Switching and separate colors for active and background apps" width="520">

### Animated app switching

Choose a style in **Design** and click different icons in the preview. You’ll see the same 0.16-second transition when you click a Dock icon or switch apps with ⌘Tab.

| Style | What happens when you switch apps |
| --- | --- |
| Standard | The previous bar shrinks to a dot as the new dot expands into a bar. |
| Classic | The previous dot shrinks slightly and the new dot grows. Both return to their original size. |
| Minimal | The previous line gets shorter and thinner as the new one grows longer and thicker. |
| Neon | The previous glow dims as light briefly spreads around the new dot. |
| Ring | The center dot disappears from the previous ring and grows into view in the new one. |
| Diamond | The previous diamond becomes an outline as the new one fills in. |

**Design → Animate App Switching** is on by default. Turn it off for instant changes in all styles. Enabling **Reduce Motion** in macOS disables the switch without changing your saved preference.

### Color modes

- Under **Design → Auto Contrast → Contrast Scope**, choose **Entire Dock** for a uniform color or **Per Icon** if brightness varies across your wallpaper. You can give the active app a **Custom** color or use **macOS Accent**.
- Under **Design → Manual Colors**, use **Change Color…** for each color. Choose **Custom** for the active app to reveal its color button. You can revoke previously granted Screen Recording access in System Settings.

### Styles and sizes

Toggle the border under **Design**. Changes under **Adjustments** apply to your Dock immediately and save automatically.

| Setting | How to use it |
| --- | --- |
| Contrast / Opacity | Adjust contrast in Auto Contrast or opacity in Manual Colors. At 0% the indicators disappear. You can halve the value for background apps. |
| Dot Size | Choose 3–10 pt in 0.5 pt steps. This also changes bar thickness. |
| Bar Length | Adjust up to 20 pt in Standard and Minimal. Click ↺ to return to twice the dot size. |
| Position | Move right to bring the indicator closer to the icon. Click ↺ to restore automatic positioning. |

## Open at Login

Enable **Indicator Settings… → General → Open at Login**. If you see **Approval Required…**, click it and allow MacDockDots under **System Settings → General → Login Items & Extensions**.

If registration fails, right-click MacDockDots under **Open at Login** and choose **Show in Finder**. Remove only a confirmed old copy with **−**, then enable Open at Login again from the copy in **Applications**.

## Language and About

Korean is the default. Choose **English** at the top of the permissions window on first launch, or go to **MacDockDots → 인디케이터 설정… → 일반 → 언어 → English**. You can switch back under **Indicator Settings… → General → Language**.

Open **About MacDockDots** from the menu bar to check your installed version, read release notes or report a bug.

<img src="docs/about.en.png" alt="About MacDockDots with Release Notes, Check for Updates and Report a Bug" width="330">

## Troubleshooting

| Symptom | What to try |
| --- | --- |
| Missing menu bar icon | Reopen MacDockDots from **Applications**. A crowded menu bar can hide icons. |
| Warning triangle | Choose **MacDockDots → Check Permissions…** to see what your color mode needs. |
| No indicators | Choose **Resume** if paused and raise contrast or opacity above 0%. |
| Duplicate dots | In Manual Colors, turn off **System Settings → Desktop & Dock → Show indicators for open applications**. Turn it back on to restore the built-in dots. |
| Off-center dots or visible traces | Click ↺ next to **Position** in **Adjustments**. Move the pointer away from the Dock and choose **MacDockDots → Detect Positions Again**. |
| Missing active bar | Choose **Standard** and switch between two apps with Dock icons. If MacDockDots can’t identify the active app, it shows only dots. |
| Update check fails | Check your internet connection. You can also download the [latest release](https://github.com/jsk9943/MacDockDot/releases/latest) directly. |

### Repair a stale permission

Use these steps only when System Settings shows access is enabled but MacDockDots still says **not granted**.

1. Select **MacDockDots → Check Permissions… → Help → Relaunch App**.
2. If access is still missing, choose **Check Permissions… → Help → Repair Permissions…** and select only the affected permission. This clears that permission for MacDockDots and keeps your display settings.
3. Grant access again in macOS and reopen the app if prompted. If necessary, use **Help → Show App in Finder** to locate the running copy, then remove only MacDockDots from the relevant list in System Settings and add it again.

### If the Dock denies access

On some macOS versions, selecting only the Dock under **Choose Apps** may still leave MacDockDots unable to read the icon list. Both color modes need that list.

Check the access scope under **System Settings → Privacy & Security → System & App Protection Overrides**. A full override lets the app control your Mac and other apps. Read [Apple’s explanation](https://support.apple.com/en-us/149699) and allow it only if you trust the app. Full Disk Access is unnecessary.

Still having trouble? [Report a bug](https://github.com/jsk9943/MacDockDot/issues) with your macOS version, MacDockDots version, color mode and a description of what happened.

## Pause, reset or remove

- To temporarily hide the indicators, choose **Pause** in the menu bar. Choose **Resume** to bring them back.
- To reset the design, choose **Indicator Settings… → Restore Defaults**. Your language, color mode and login preference stay the same.
- To uninstall, choose **Reinstall or Remove… → Reset Settings and Quit…**. This removes the login item, saved settings and backup. Move the selected app to the Trash in Finder and optionally remove its permissions in System Settings.

[↑ Back to top](#readme-top)

</details>

---

[개인정보 처리방침](PRIVACY.md) · [Privacy Policy](PRIVACY.en.md) · [MIT License](LICENSE) · [Sparkle](https://sparkle-project.org/)
