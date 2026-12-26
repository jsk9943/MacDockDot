<a name="readme-top"></a>

# <img src="docs/icon.png" width="44" alt=""> MacDockDots

MacDockDots는 Dock 배경 밝기에 맞춰 인디케이터 색상을 자동으로 조절하는 macOS 메뉴 막대 앱입니다. 현재 사용 중인 앱과 다른 실행 앱을 한눈에 구분하고, 색상과 모양을 직접 설정할 수 있습니다.

MacDockDots is a macOS menu bar app that automatically adjusts Dock indicator colors for better contrast. You can easily tell the active app from other running apps and customize indicator colors and shapes.

**[다운로드 / Download](https://github.com/jsk9943/MacDockDot/releases/latest)** · Apple Silicon · macOS 15.2+

<details>
<summary><strong>한국어 사용 설명서</strong></summary>

[설치](#설치-방법) · [언어 변경](#언어와-앱-정보) · [표시 설정](#표시-설정) · [업데이트](#업데이트-및-재설치) · [문제 해결](#문제가-있을-때) · [제거](#초기화-및-제거)

**수동 색상은 Dock 접근 권한만 필요합니다.** 자동 대비는 화면 기록 권한도 사용합니다. 화면 이미지와 실행 앱 목록은 Mac 안에서만 처리하며 파일에 저장하거나 외부로 전송하지 않습니다.

## 설치 방법

Apple Silicon(M 시리즈) Mac과 macOS 15.2 이상에서 사용할 수 있습니다. 설치용 DMG에는 실행 앱이 들어 있으며 Xcode가 필요 없습니다.

1. [MacDockDots 다운로드](https://github.com/jsk9943/MacDockDot/releases/latest)에서 받을 수 있습니다.
2. 열린 창에서 **MacDockDots.app**을 **Applications(응용 프로그램)** 폴더로 끌어 놓습니다. 복사가 끝나면 Finder에서 설치 디스크를 추출합니다.
3. **응용 프로그램 → MacDockDots**를 엽니다. 화면 기록 없이 쓰려면 안내창 위쪽에서 **수동 색상 · 화면 기록 없이**를 선택하세요. 두 모드 모두 **Dock 접근 설정 열기**를 누릅니다. 시스템 설정에서 MacDockDots를 켜세요. 앱이 실제로 Dock 아이콘 목록을 읽을 수 있는지 확인합니다. **Dock이 접근을 거부했습니다**가 뜨면 아래 권한 안내를 확인하세요.
4. 수동 색상은 Dock 접근을 허용하면 준비가 끝납니다. **자동 대비**를 선택했다면 다음 단계에서 **화면 기록 설정 열기**를 눌러 MacDockDots의 화면 기록을 켭니다. macOS가 다시 열기를 요청하면 진행하세요. 이미 허용한 단계는 건너뜁니다.

**메뉴 막대에서 사각형 세 개 아래에 점과 막대가 있는 아이콘**을 찾아보세요. 기본 스타일에서는 현재 사용 중인 앱 아래에 짧은 막대가, 나머지 실행 앱 아래에는 둥근 점이 표시됩니다. MacDockDots 자체는 Dock에 나타나지 않습니다.

다음 로그인부터도 실행하려면 **MacDockDots → 인디케이터 설정… → 일반 → 로그인 시 자동 실행**을 켜세요. 처음 설치할 때는 꺼져 있습니다.

<details>
<summary><strong>처음 실행할 때 보안 경고가 나타나는 경우</strong></summary>

1.5.3 빌드 17부터 배포용 앱은 고정된 자체 서명 인증서를 사용합니다. Apple의 공증을 받지 않은 배포본은 macOS에서 첫 실행이 차단될 수 있습니다.

- 개발자를 확인할 수 없다는 경고가 나오면 먼저 다운로드 출처와 파일을 확인하세요. 신뢰할 수 있는 배포본임을 확인한 경우에만 **시스템 설정 → 개인정보 보호 및 보안** 하단에서 MacDockDots 옆의 **그래도 열기**를 선택하고 화면 안내를 따르세요.
- 악성 소프트웨어가 감지되었거나 파일이 손상되었다는 경고가 표시되면 실행을 중단하세요. [Apple의 Mac 앱 보안 안내](https://support.apple.com/ko-kr/102445)를 확인하세요.

</details>

<details>
<summary><strong>권한을 허용하는 자세한 방법</strong></summary>

안내를 닫았다면 메뉴 막대 **MacDockDots → 권한 확인…**에서 다시 열 수 있습니다. 설정 버튼을 누르면 안내창이 시스템 설정 옆으로 이동합니다. 파란 테두리와 움직이는 포인터는 **예시 화면**에 표시됩니다. 실제 클릭은 시스템 설정에서 하세요. 창이 겹치면 안내창의 제목 막대를 드래그해 옮길 수 있습니다.

| 1. Dock 접근                                                                                                        | 2. 화면 기록 (자동 대비만)                                                                             |
| ------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| <img src="docs/dock-access.png" alt="Dock 접근 안내에서 MacDockDots 스위치를 가리키는 포인터" width="310">          | <img src="docs/screen-recording.png" alt="화면 기록 권한 설정 안내" width="310">                       |
| **손쉬운 사용** 또는 **시스템 및 앱 보호 기능 오버라이드**에서 허용합니다. 실행 중인 앱과 아이콘 위치를 확인합니다. | **화면 및 시스템 오디오 녹음**에서 화면 기록을 켭니다. 오디오만 허용하면 배경 밝기를 읽을 수 없습니다. |

- 목록에 MacDockDots가 없으면 안내창의 **목록에 없을 때 → MacDockDots 경로 복사**를 누르세요. 시스템 설정에서 목록 아래 **+**를 누르고 파일 선택 창에서 **⇧⌘G**를 누른 뒤 복사한 경로를 붙여 넣고 Return을 누릅니다. 현재 실행한 앱이 맞는지 확인하고 추가합니다.
- macOS 버전에 따라 메뉴 이름이 다릅니다. macOS 27.3 이상에서는 **시스템 및 앱 보호 기능 오버라이드**에서 MacDockDots를 추가하세요. [Apple의 제어 권한 안내](https://support.apple.com/ko-kr/149699)
- 권한은 다른 앱의 정보나 화면에 접근할 수 있게 합니다. 신뢰하는 앱에만 허용하세요. MacDockDots는 전체 디스크 접근 권한이나 마이크 권한을 요청하지 않습니다.
- macOS에서 종료 후 다시 열기를 요청하면 진행하세요. 필요한 권한을 켰는데 안내가 바뀌지 않으면 **도움말 → 앱 다시 실행**을 누르세요.

</details>

### Dock이 접근을 거부하는 경우

macOS 27.3.1에서 **앱 선택**으로 Dock만 허용하면 권한 확인을 통과해도 Dock이 실제 아이콘 목록 요청을 거부하는 경우가 있습니다. 이때 두 색상 모드 모두 표시할 수 없습니다. 화면 기록이나 전체 디스크 접근 권한을 추가해도 이 문제는 해결되지 않습니다.

1. **시스템 설정 → 개인정보 보호 및 보안 → 시스템 및 앱 보호 기능 오버라이드**에서 MacDockDots의 접근 범위를 확인합니다.
2. 더 넓은 권한을 허용하려면 **시스템 및 앱 보호 기능 오버라이드 허용**을 선택합니다. 이 권한은 Mac과 다른 앱도 제어할 수 있으므로 [Apple의 권한 설명](https://support.apple.com/ko-kr/149699)을 읽고 동의할 때만 진행하세요. 선택지가 보이지 않으면 이 목록에서 MacDockDots만 제거한 뒤 **+**로 응용 프로그램 폴더의 MacDockDots를 다시 추가할 수 있습니다.
3. 앱은 Dock에 다시 연결을 시도합니다. macOS에서 요청하면 MacDockDots를 다시 여세요.

## 언어와 앱 정보

1.5.1부터 **한국어가 기본 언어**입니다. 첫 실행 때 권한 안내 창 상단의 **언어**에서 English를 선택할 수 있습니다. 이후에는 **MacDockDots → 인디케이터 설정… → 일반 → 언어**에서 바꾸세요. 앱을 다시 열 필요가 없으며 다음 실행에도 선택한 언어가 유지됩니다. macOS의 권한 대화상자와 Sparkle의 업데이트 창은 시스템 언어 설정을 따를 수 있습니다.

메뉴 막대 또는 일반 설정에서 **MacDockDots 정보**를 열면 현재 버전과 빌드 번호, 개발자를 확인하고 업데이트를 확인할 수 있습니다. GitHub 저장소와 버그 제보 페이지를 열거나 앱에 포함된 개인정보 처리방침과 오픈소스 라이선스를 읽을 수 있습니다.

<img src="docs/about.png" alt="MacDockDots 정보 창의 버전, 업데이트 확인 및 문서 버튼" width="330">

## 표시 설정

메뉴 막대에서 **MacDockDots → 인디케이터 설정…**을 여세요. 미리보기에서 아이콘을 클릭하면 활성 앱 표시가 이동합니다. 오른쪽 위의 해와 달 버튼으로 밝은 배경과 어두운 배경을 비교할 수 있습니다. 미리보기 조작은 실제 앱이나 Mac의 화면 모드에 영향을 주지 않습니다.

- **디자인**에서 여섯 가지 모양을 비교하고 테두리와 색상을 고릅니다.
- **세부 조절**에서 크기와 위치, 대비 또는 불투명도를 조절합니다. 슬라이더 옆의 −와 +로 한 단계씩 움직일 수 있습니다.
- **일반**에서 언어, 앱 정보, 로그인 시 자동 실행, 권한 확인, 재설치 및 제거를 관리합니다.
- **업데이트**에서 새 버전을 확인하고 자동 확인과 설치 여부를 선택합니다.

표시 설정을 바꾸면 실제 Dock에 바로 적용되고 자동으로 저장됩니다.

<img src="docs/manual-colors.png" alt="수동 색상 모드에서 활성 앱과 백그라운드 앱의 색상을 선택하는 설정창" width="520">

### 색상 모드

- **자동 대비**가 기본값입니다. **디자인 → 대비 기준**에서 **Dock 전체**(기본값)를 선택하면 실행 중인 앱의 표시 위치에서 측정한 밝기의 중앙값으로 흰색 또는 검은색을 정합니다. **아이콘별**을 선택하면 같은 화면에서 각 아이콘 주변의 밝기에 따라 색상을 따로 정합니다. 활성 앱만 **직접 선택**이나 **macOS 강조색**으로 바꿀 수 있습니다.
- **수동 색상**에서는 활성 앱과 백그라운드 앱의 색상을 각각 고릅니다. 활성 앱은 macOS 강조색을 쓸 수도 있습니다. 화면 기록 권한을 요청하거나 화면을 캡처하지 않습니다. 이미 허용한 권한은 macOS에 남아 있으므로 원하면 시스템 설정에서 해제하세요.
- **색상 변경…**을 누르면 설정창 앞에서 macOS 색상 선택기가 열립니다. 활성 앱은 **직접 선택**으로 설정해야 이 버튼이 보입니다. 창 제목에서 현재 변경 중인 대상을 확인할 수 있습니다.
- **수동 색상에서 점이 겹치면** 시스템 설정 → 데스크탑 및 Dock에서 열려 있는 앱의 표시기를 끄세요. 수동 모드에서는 macOS 기본 점을 가리지 않습니다. 앱이 Dock 설정을 변경하지 않으므로 나중에 기본 점이 필요하면 직접 다시 켜세요.

### 스타일과 크기

| 스타일     | 활성 앱             | 백그라운드 앱 |
| ---------- | ------------------- | ------------- |
| 기본       | 짧은 막대           | 둥근 점       |
| 클래식     | 둥근 점             | 둥근 점       |
| 미니멀     | 길고 굵은 선        | 짧고 가는 선  |
| 네온       | 빛나는 점           | 빛나는 점     |
| 링         | 가운데 점이 있는 링 | 빈 링         |
| 다이아몬드 | 채운 마름모         | 빈 마름모     |

| 항목                               | 기본값 | 조절 방법                                                                                                                                                                        |
| ---------------------------------- | ------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 색상 대비 / 불투명도               | 100%   | 자동 대비에서는 대비를, 수동 색상에서는 불투명도를 조절합니다. 0%이면 추가 표시가 사라집니다.                                                                                    |
| 점 크기                            | 6pt    | 3~10pt에서 0.5pt씩 조절합니다. 막대의 두께도 함께 바뀝니다.                                                                                                                      |
| 막대 길이                          | 자동   | 기본과 미니멀 스타일에서 최대 20pt까지 조절합니다. 막대 길이 옆의 ↺를 누르면 점 크기의 두 배로 맞춥니다.                                                                         |
| 점 위치                            | 자동   | 오른쪽으로 옮길수록 아이콘에 가까워집니다. 점 위치 옆의 ↺를 누르면 감지한 기본 위치로 돌아갑니다. 수동 색상 또는 위치 감지 실패 시 화면 가장자리에서 8pt 안쪽을 기준으로 합니다. |
| 테두리                             | 켬     | 배경과 구분하기 쉽도록 밝거나 어두운 테두리를 더합니다.                                                                                                                          |
| 백그라운드 앱 대비 / 불투명도 절반 | 켬     | 활성 앱이 80%이면 다른 실행 앱에는 40%를 적용합니다.                                                                                                                             |

**기본값 복원**은 현재 색상 모드와 로그인 항목을 유지하고 디자인 설정만 초기화합니다. 이전 버전의 대비, 크기, 위치 보정, 백그라운드 옵션과 재설치 백업도 불러올 수 있습니다.

## 로그인 시 자동 실행

**MacDockDots → 인디케이터 설정… → 일반 → 로그인 시 자동 실행**을 켜면 현재 사용자 계정으로 로그인할 때 메뉴 막대에서 시작합니다. DMG 속 앱을 먼저 응용 프로그램 폴더로 복사하세요.

- **승인 필요…**가 표시되면 버튼을 눌러 **시스템 설정 → 일반 → 로그인 항목 및 확장 프로그램**에서 MacDockDots를 허용하세요. 등록은 됐지만 아직 자동 실행할 수 없는 상태입니다.
- 토글을 끄면 다음 로그인부터 자동으로 시작하지 않습니다. 지금 실행 중인 앱은 계속 작동합니다.
- 표시 설정의 **기본값 복원**과 로그인 항목은 별개입니다. 이미 macOS에서 등록했다면 앱은 시스템이 보고한 상태를 표시합니다.

### 자동 실행을 켤 때 등록이 거부되거나 +로 추가되지 않는 경우

이전 빌드에서 앱을 옮기면 로그인 항목이 예전 사본을 계속 가리킬 수 있습니다.

1. **시스템 설정 → 일반 → 로그인 항목 및 확장 프로그램 → 로그인 시 열기**에서 `previous.bundle-backup` 또는 기존 MacDockDots를 우클릭하고 **Finder에서 보기**를 선택합니다.
2. `MacDockDots/.build/build.…/previous.bundle-backup` 등 **MacDockDots의 이전 사본으로 확인된 항목만** 목록에서 선택하고 **−**를 누릅니다. 출처를 모르는 항목은 그대로 두세요.
3. 기존 앱을 종료하고 **응용 프로그램**에 설치한 MacDockDots를 엽니다. **인디케이터 설정… → 일반 → 로그인 시 자동 실행**을 켜고 목록에 MacDockDots가 나타나는지 확인하세요. 손쉬운 사용과 화면 기록을 초기화할 필요는 없습니다.

## 업데이트 및 재설치

**1.5.0 빌드 13부터 앱 안에서 업데이트할 수 있습니다.** 이전 빌드를 쓰고 있다면 아래 방법으로 한 번 직접 교체하세요. 기존 표시 설정은 유지됩니다.

- **인디케이터 설정… → 업데이트 → 업데이트 내역** 또는 **MacDockDots 정보 → 업데이트 내역**에서 버전별 변경 사항을 볼 수 있습니다. 현재 버전은 펼쳐져 있으며, 이전 버전은 제목을 눌러 확인하세요. 인터넷 연결 없이도 이용할 수 있습니다.
- **수동 확인**은 메뉴 막대의 **MacDockDots → 업데이트 확인…** 또는 **인디케이터 설정… → 업데이트 → 지금 확인…**을 누르세요. 자동 확인을 꺼도 사용할 수 있습니다.
- **자동으로 업데이트 확인**을 켜면 앱 실행 중 하루 한 번을 기준으로 GitHub 최신 정식 릴리스를 확인합니다. 메뉴 막대 아이콘이 다운로드 화살표로 바뀌면 메뉴에서 새 버전을 확인하세요.
- **자동으로 다운로드 및 설치**를 함께 켜면 새 버전을 미리 받아 앱 종료 시 설치합니다. macOS가 승인을 요청할 수 있습니다. 자동 확인을 끄면 자동 설치도 꺼집니다. 처음에는 두 옵션 모두 꺼져 있습니다.

<img src="docs/updates.png" alt="현재 버전과 수동 확인 버튼, 자동 확인과 설치 옵션이 있는 업데이트 탭" width="520">

### 직접 교체 또는 재설치

앱을 종료하고 원래 위치에서 같은 이름의 새 앱으로 교체하세요. 설정을 백업하려면 다음 순서로 진행하세요.

1. 1.3.0 이상에서는 **MacDockDots → 재설치 및 제거… → 설정 유지하고 종료**를 선택할 수 있습니다. 앱이 실행 파일을 Finder에서 선택하고 종료합니다.
2. 기존 앱 위치에 새 앱을 복사해 대치합니다. 응용 프로그램 폴더에 설치했다면 그 폴더에서 다시 실행합니다.
3. 새 앱은 기존 표시 설정을 우선하고, 빠진 값만 백업에서 채웁니다. 설정을 불러온 후 일회용 백업을 삭제합니다. 로그인 항목과 macOS 권한은 별도로 확인합니다.

백업은 `~/Library/Application Support/MacDockDots/reinstall.json`에 저장되며 색상 모드와 스타일을 포함한 표시 설정만 저장합니다. 권한이나 계정 정보는 들어 있지 않습니다. 재설치할 때는 **설정 초기화 후 종료…**를 사용하지 마세요.

## 문제가 있을 때

| 증상                                         | 확인할 내용                                                                                                                                                                                |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 메뉴 막대에 MacDockDots 아이콘이 보이지 않음 | 응용 프로그램 폴더에서 MacDockDots를 다시 엽니다. 메뉴 막대에 다른 아이콘이 많으면 일부가 가려질 수 있습니다.                                                                              |
| 점이 바뀌지 않음                             | **MacDockDots → 권한 확인…**에서 현재 모드에 필요한 권한을 확인하고 일시 정지 상태라면 **다시 시작**을 선택합니다. 대비나 불투명도도 0%보다 높게 설정하세요.                               |
| 점이 두 개로 보이거나 아래에 흔적이 남음     | 수동 색상은 macOS 기본 표시기를 끄세요. 자동 대비는 **인디케이터 설정… → 세부 조절**에서 점 위치 옆의 ↺를 누릅니다. 마우스를 Dock에서 뗀 뒤 **MacDockDots → 위치 다시 감지**를 선택합니다. |
| 활성 앱 막대가 보이지 않음                   | 기본 스타일에서 Dock에 아이콘이 있는 두 앱을 번갈아 선택해 보세요. 활성 앱을 하나로 식별할 수 없으면 점만 표시합니다.                                                                      |
| 새 버전을 확인할 수 없음                     | 인터넷 연결과 [최신 정식 릴리스](https://github.com/jsk9943/MacDockDot/releases/latest)의 첨부 파일을 확인하세요. 서명된 `appcast.xml`이 없는 릴리스는 앱에서 확인할 수 없습니다.          |
| 메뉴 막대에 경고 삼각형이 표시됨             | **MacDockDots → 권한 확인…**에서 현재 모드에 필요한 권한을 확인하세요. 권한이 복구되면 경고가 사라지고 표시가 재개됩니다.                                                                  |

1.5.3부터 최초 설정을 마치면 업데이트나 재시동 후 권한 안내창이 자동으로 열리지 않습니다. 다만 1.5.3으로 업데이트한 기존 사용자에게는 처음 권한을 확인할 때 필요한 접근이 거부되거나 누락되면 한 번만 안내합니다. **권한 설정하기**를 누르면 권한 안내창이 열립니다. **나중에**를 선택하면 메뉴 막대에 경고만 남습니다. 처음 확인했을 때 정상이면 이후 권한이 바뀌어도 메뉴 막대에만 경고합니다.

### 이전 권한 등록이 남아 있을 때

1. **MacDockDots → 권한 확인… → 도움말 → 앱 다시 실행**으로 먼저 상태를 확인합니다.
2. 이미 허용한 항목이 계속 미허용으로 표시되면 **도움말 → 권한 등록 복구…**에서 해당 권한 하나만 선택합니다. 처음 설치할 때는 복구할 필요가 없습니다.
3. 확인 후 macOS에서 해당 권한을 다시 허용하세요. 이 기능은 현재 사용자의 MacDockDots에 한해 선택한 권한의 이전 등록을 초기화합니다. 자동으로 권한을 부여하지 않습니다. macOS가 앱을 종료하면 다시 여세요.
4. 복구가 안 되면 시스템 설정에서 **MacDockDots.app**만 **−**로 제거하고 **+**로 다시 추가합니다. **도움말 → Finder에서 앱 보기**로 현재 실행 파일을 확인하세요.

임시 서명에서 자체 서명으로 바뀌는 첫 업데이트나 macOS가 기존 권한을 인정하지 않는 경우에는 재승인이 필요할 수 있습니다. 이때 앱 설정이나 다른 앱의 권한을 지울 필요가 없습니다.

## 초기화 및 제거

- **잠시 끄기** · **MacDockDots → 일시 정지**는 추가 표시와 배경 측정을 멈춥니다.
- **표시 설정만 초기화** · **MacDockDots → 인디케이터 설정… → 기본값 복원**을 누릅니다.
- **앱 제거** · **MacDockDots → 재설치 및 제거… → 설정 초기화 후 종료…**를 선택하고 확인합니다. 앱은 로그인 항목 해제를 먼저 시도하고, 성공하면 언어, 표시 설정, 업데이트 환경설정과 재설치 백업을 삭제하고 종료합니다. 로그인 항목 해제에 실패하면 설정은 유지됩니다.
- **마지막 단계** · Finder에서 선택된 `MacDockDots.app`을 휴지통으로 옮깁니다. 필요하면 개인정보 보호 및 보안에서 해당 앱의 손쉬운 사용과 화면 기록 등록도 제거합니다. 프로젝트나 다른 파일은 삭제하지 마세요.

## 동작과 확인

- 손쉬운 사용 API로 실행 중인 앱과 아이콘 위치를 확인합니다. 앱이 시작되거나 종료되면 기존 앱의 점을 유지하면서 Dock의 이동을 추적합니다. 위치가 안정되면 고속 추적을 끝내며, 한 번의 앱 변경에 따른 추적은 최대 1초입니다.
- Dock 확대 효과에 맞추기 위해 마우스 이동 이벤트로 포인터가 Dock 근처인지 확인합니다. 클릭이나 키 입력은 수집하지 않습니다. 이전 위치 조회가 끝나기 전에는 다음 요청을 쌓지 않습니다.
- Dock 확대가 켜져 있고 마우스가 Dock을 따라 빠르게 움직이면 가까운 아이콘의 실제 이동 속도로 다음 화면에 표시될 위치를 예측합니다. 보정 범위는 최대 한 프레임(16.7ms 이내), 5pt입니다. 멈추거나 방향을 바꾸면 실제 좌표로 돌아갑니다. 앱 실행·종료 처리 중이거나 macOS의 동작 줄이기가 켜져 있으면 예측을 사용하지 않습니다.
- 기본 추적 목표는 초당 60회입니다. 저전력 모드, 메모리 8GB 이하, 활성 CPU 코어 6개 이하, 높은 발열 또는 반복되는 위치 조회 지연이 감지되면 예측을 끄고 초당 30회를 목표로 합니다. [성능 비교 및 재현 방법](Tests/Performance/README.md)을 참고하세요.
- 앱 실행·종료 알림으로 실행 목록을 갱신하고 60초마다 전체 목록을 확인합니다. 아이콘 위치가 그대로면 대기 중 위치 조회 간격을 15초 후 두 배, 60초 후 네 배로 늘립니다. Dock이 다른 화면으로 이동하면 새로 읽은 좌표를 바로 사용합니다.
- 자동 대비는 대기 중 약 3초(절전 시 5초)마다 밝기를 측정합니다. 모든 아이콘 주변의 밝기가 계속 일정하면 측정 간격을 최대 12초(절전 시 20초)까지 늘립니다. 캡처에 실패하면 1초부터 최대 30초까지 재시도 간격을 늘립니다. 이동 중에는 기존 색상을 유지하고 정지 후 다시 측정합니다. Dock이 숨겨지면 측정을 멈추고 화면이 꺼지면 주기적인 확인도 중단합니다.
- 화면 기록 권한은 화면 전체를 볼 수 있는 권한입니다. 이 앱은 자동 대비 모드에서만 Dock 가장자리의 실행 아이콘 구간에서 두께 22pt의 영역만 캡처합니다. 배경 측정은 위치 추적과 따로 수행합니다. 화면 이미지는 디스크에 저장하거나 전송하지 않으며 오디오를 수집하지 않습니다.
- 자동 대비 모드에서 기본 인디케이터가 켜져 있으면 원래 점 양옆의 색을 줄마다 읽어 배경을 복원합니다. 움직이는 배경이나 복잡한 무늬에서는 일부 흔적이 남을 수 있습니다. 기본 표시를 꺼 둔 경우에는 복원 처리를 건너뜁니다.

## 라이선스

MacDockDots는 [MIT 라이선스](LICENSE)로 배포합니다. 수정, 재배포, 상업적 이용이 가능합니다. 소프트웨어의 사본이나 상당 부분을 배포할 때는 저작권 표시와 라이선스 전문을 포함해 주세요.

업데이트에는 [Sparkle](https://sparkle-project.org/)을 사용합니다. 앱 번들의 `Contents/Resources/Sparkle-LICENSE`에 해당 라이선스를 포함합니다.

[↑ 맨 위로](#readme-top)

</details>

<details>
<summary><strong>English guide</strong></summary>

[Install](#install) · [Language](#language-and-about) · [Customize](#customize-the-indicators) · [Updates](#updates-and-reinstallation) · [Troubleshooting](#troubleshooting) · [Uninstall](#pause-reset-or-remove)

**Manual Colors needs only Dock access.** Auto Contrast also needs Screen Recording. Screen images and lists of running apps stay in memory on your Mac. MacDockDots never writes them to disk or sends them elsewhere.

## Install

Requires an Apple Silicon Mac and macOS 15.2 or later. The disk image includes the app. You don’t need Xcode to run it.

1. [Download the latest release](https://github.com/jsk9943/MacDockDot/releases/latest) and open the DMG.
2. Drag **MacDockDots.app** to **Applications**. Once copying finishes, eject the disk image in Finder.
3. Open **Applications → MacDockDots**, then select **English**. To skip Screen Recording, choose **Manual · No Screen Recording**. In either mode, click **Open Dock Access Settings** and enable MacDockDots. The app checks that the Dock actually returns its list of icons.
4. Manual Colors is ready once Dock access works. For **Auto Contrast**, click **Open Screen Recording Settings**, enable MacDockDots and reopen it if prompted. Granted permissions are skipped.

Look for **three squares above two dots and a bar** in the menu bar. With the Standard style, a short bar marks the active app and dots mark other running apps. MacDockDots itself has no Dock tile.

To launch automatically, enable **MacDockDots → Indicator Settings… → General → Open at Login**. It starts off.

<details>
<summary><strong>If macOS blocks the first launch</strong></summary>

Release builds use a persistent self-signed certificate starting with 1.5.3 build 17. macOS may block an unnotarized build.

- If macOS can’t verify the developer, check the source and file first. Only if you trust the release, use **Open Anyway** next to MacDockDots in **System Settings → Privacy & Security** and follow the prompts.
- Stop if macOS reports malware or a damaged file. See [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445).

</details>

<details>
<summary><strong>Grant permissions step by step</strong></summary>

Reopen the guide from **MacDockDots → Check Permissions…**. The guide moves beside System Settings. The blue outline and moving pointer are examples. Click the actual controls in System Settings. Drag the guide by its title bar if it overlaps the controls.

| 1. Dock access                                                                                                               | 2. Screen Recording for Auto Contrast                                                                        |
| ---------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| <img src="docs/dock-access.en.png" alt="Dock access instructions" width="310">                                               | <img src="docs/screen-recording.en.png" alt="Screen Recording instructions" width="310">                     |
| Enable MacDockDots under **Accessibility** or **System & App Protection Overrides** to find running apps and icon positions. | Enable screen access under **Screen & System Audio Recording**. Audio-only access cannot measure brightness. |

- If the app is missing, choose **App Missing? → Copy MacDockDots Path**. Click **+** below the list in System Settings. Press **⇧⌘G**, paste the path and press Return. Confirm it points to the running app and add it.
- Names vary by macOS version. On macOS 27.3 or later, look for **System & App Protection Overrides**. See [Apple’s guide to app control permissions](https://support.apple.com/en-us/149699).
- Grant access only to apps you trust. These permissions can expose other apps or screen contents. MacDockDots never requests Full Disk Access or microphone access.
- Reopen the app if macOS asks. If the guide doesn’t advance after you grant access, select **Help → Relaunch App**.

</details>

### If the Dock denies access

On macOS 27.3.1, choosing only the Dock under **Choose Apps** can pass the initial permission check while the Dock still refuses to return its icons. Neither color mode can display indicators in this case. Screen Recording and Full Disk Access won’t resolve this issue.

1. Check the access scope for MacDockDots under **System Settings → Privacy & Security → System & App Protection Overrides**.
2. A broader override can allow control of your Mac and other apps. Read [Apple’s explanation](https://support.apple.com/en-us/149699) and enable it only if you understand and accept that access. If the options are missing, remove only MacDockDots from the list and use **+** to add the copy in Applications again.
3. MacDockDots retries the connection. Reopen it if macOS asks.

## Language and About

**Korean is the default.** Starting with 1.5.1, select **English** at the top of the permissions window on first launch. If you already use MacDockDots, open **MacDockDots → 인디케이터 설정… → 일반 → 언어 → English**. You can switch back under **Indicator Settings… → General → Language**. Your choice applies immediately and persists across launches. macOS permission prompts and Sparkle dialogs may follow your system language.

Open **About MacDockDots** from the menu bar or General settings to see the developer, version and build number. You can check for updates, visit GitHub, report a bug, or read the bundled privacy policy and licenses offline.

<img src="docs/about.en.png" alt="About MacDockDots with the installed version and links to updates and documents" width="330">

## Customize the indicators

Open **MacDockDots → Indicator Settings…**. Click icons in the preview to move the active indicator. Use the sun and moon to compare backgrounds. These preview controls leave real apps and the system appearance unchanged.

- **Design** lets you choose from six styles, set colors and toggle borders.
- **Adjustments** controls size, position, contrast and opacity. Use − and + to move one step at a time.
- **General** includes language, About, Open at Login, permissions, reinstallation and removal.
- **Updates** offers manual checks and automatic check and installation options.

Changes apply to the Dock immediately and are saved automatically.

<img src="docs/manual-colors.en.png" alt="Setting separate active and background colors in Manual Colors" width="520">

### Color modes

- **Auto Contrast** is the default. Under **Design → Contrast Scope**, **Entire Dock** (default) chooses black or white from the median brightness at the indicator positions. **Per Icon** uses the brightness near each icon from the same capture. You can override the active app with **Custom** or **macOS Accent**.
- **Manual Colors** lets you choose separate active and background colors, including the macOS accent for the active app. It skips screen capture and never requests Screen Recording. Revoke any earlier grant in System Settings if you wish.
- Click **Change Color…** to open the macOS color panel in front of settings. Choose **Custom** first for the active app. The panel title identifies the color being edited.
- **If dots overlap in Manual Colors**, turn off **Show indicators for open applications** in **System Settings → Desktop & Dock**. Manual Colors leaves the built-in dots visible. MacDockDots leaves your Dock settings unchanged, so turn this option back on yourself if needed.

### Styles and sizes

| Style    | Active app             | Background apps       |
| -------- | ---------------------- | --------------------- |
| Standard | Short bar              | Round dot             |
| Classic  | Round dot              | Round dot             |
| Minimal  | Longer, thicker line   | Shorter, thinner line |
| Neon     | Glowing dot            | Glowing dot           |
| Ring     | Ring with a center dot | Hollow ring           |
| Diamond  | Filled diamond         | Hollow diamond        |

| Setting                             | Default   | How it works                                                                                                                                                   |
| ----------------------------------- | --------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Contrast / Opacity                  | 100%      | Adjust contrast in Auto Contrast or opacity in Manual Colors. At 0% the added indicators disappear.                                                            |
| Dot Size                            | 6 pt      | Choose 3–10 pt in 0.5 pt steps. This also changes bar thickness.                                                                                               |
| Bar Length                          | Automatic | Up to 20 pt in Standard and Minimal. Click ↺ to return to twice the dot size.                                                                                  |
| Position                            | Automatic | Move right to approach the icon. Click ↺ to restore the detected position. The fallback is 8 pt from the screen edge in Manual Colors or when detection fails. |
| Border                              | On        | Adds a light or dark outline.                                                                                                                                  |
| Halve background contrast / opacity | On        | At 80% for the active app, other running apps use 40%.                                                                                                         |

**Restore Defaults** resets only the design. It preserves language, color mode and login preferences. Settings and reinstall backups from earlier versions remain compatible.

## Open at Login

Copy the app to Applications before enabling **Indicator Settings… → General → Open at Login**. This launches MacDockDots in the menu bar when you sign in.

- **Approval Required…** opens **System Settings → General → Login Items & Extensions**. Allow MacDockDots there to complete registration.
- Disabling this switch takes effect at the next login. The current session continues.
- The switch reflects the registration reported by macOS, even after a design reset.

### If registration fails

A login item may still point to an older copy after the app moves.

1. Under **System Settings → General → Login Items & Extensions → Open at Login**, right-click a previous MacDockDots entry or `previous.bundle-backup` and choose **Show in Finder**.
2. Use **−** only for a confirmed old MacDockDots copy, such as `MacDockDots/.build/build.…/previous.bundle-backup`. Leave unfamiliar entries alone.
3. Quit the older copy, open the app in Applications, enable **Open at Login** again and verify the entry. You can keep your existing permissions.

## Updates and reinstallation

**In-app updates are available from 1.5.0 build 13.** For an older build, replace the app manually once. Your display settings carry over.

- Open **Indicator Settings… → Updates → Release Notes** or **About MacDockDots → Release Notes** to browse changes offline. The current version opens expanded. Select an older version to see its changes.
- Select **MacDockDots → Check for Updates…** or **Indicator Settings… → Updates → Check Now…** at any time.
- Enable **Automatically check for updates** to check the latest stable GitHub release about once a day while the app runs. A download arrow in the menu bar signals an available update.
- **Automatically download and install** downloads the update in advance and installs it when you quit. macOS may ask for approval. Turning off automatic checks also disables automatic installation. Both start off.

<img src="docs/updates.en.png" alt="Updates tab showing the build, manual check button and automatic update options" width="520">

### Replace or reinstall manually

Quit the app and replace it in the same location. To make a backup first, follow these steps.

1. From 1.3.0 onward, choose **MacDockDots → Reinstall or Remove… → Keep Settings and Quit**. Finder selects the app before it quits.
2. Replace it with the new copy and open it from the same folder.
3. The app keeps existing settings, fills missing values from the backup and deletes the backup after a successful restore. Verify login items and permissions separately.

The backup at `~/Library/Application Support/MacDockDots/reinstall.json` contains display preferences including color mode and style. It excludes permissions and account information. Avoid **Reset Settings and Quit…** when reinstalling.

## Troubleshooting

Starting with 1.5.3, the permission guide stays closed after setup, including after an update or restart. Existing users updating to 1.5.3 receive a one-time notice only if the initial check confirms a required permission is missing or denied. Choose **Set Up Permissions** to open the guide or **Later** to leave just the menu bar warning. If the initial check succeeds, any later permission issues only trigger the menu bar warning.

| Symptom                          | What to check                                                                                                                                                                           |
| -------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Missing menu bar icon            | Reopen MacDockDots from Applications. A crowded menu bar can hide icons.                                                                                                                |
| Indicators don’t change          | Use **Check Permissions…**, select **Resume** if paused and raise contrast or opacity above 0%.                                                                                         |
| Duplicate dots or visible traces | In Manual Colors, disable built-in indicators. In Auto Contrast, click ↺ next to Position under Adjustments. Move the pointer away from the Dock and choose **Detect Positions Again**. |
| Missing active bar               | With Standard selected, alternate between two apps with Dock icons. If the active app can’t be uniquely identified, only dots appear.                                                   |
| Update check fails               | Check your connection and the [latest release](https://github.com/jsk9943/MacDockDot/releases/latest). The release must include a signed `appcast.xml`.                                 |
| Warning triangle in the menu bar | Open **MacDockDots → Check Permissions…** to review access for your mode. The warning clears and indicators resume when access returns.                                                 |

### Repair a stale permission

1. First try **Check Permissions… → Help → Relaunch App**.
2. If a granted permission still appears missing, use **Help → Repair Permissions…** and choose only that permission. New installations can skip repair.
3. Confirm and grant the permission again in macOS. Repair clears the selected record only for this user’s MacDockDots and cannot grant access. Reopen the app if macOS quits it.
4. If needed, remove only MacDockDots with **−** in System Settings and add it again with **+**. Use **Help → Show App in Finder** to locate the running copy.

macOS may require renewed approval, particularly when switching from ad-hoc signing to a persistent self-signed certificate. Your settings and other apps’ permissions can stay in place.

## Pause, reset or remove

- **Pause** stops indicators and brightness sampling.
- **Indicator Settings… → Restore Defaults** resets the design.
- **Reinstall or Remove… → Reset Settings and Quit…** removes the login item first, then clears language, display preferences, update settings and the reinstall backup. If login item removal fails, preferences are preserved.
- Move the selected `MacDockDots.app` to the Trash in Finder. Optionally remove its Accessibility and Screen Recording entries in Privacy & Security. Keep unrelated files and project sources.

## How it works

- The Accessibility API provides running apps and icon positions. When apps launch or quit, existing indicators follow the Dock until it settles, for up to one second per change.
- Pointer movement indicates when the cursor approaches a magnified Dock. The app collects no clicks or keystrokes and avoids queuing overlapping position requests.
- For fast motion along a magnified Dock, measured icon velocity predicts positions up to one frame (16.7 ms) and 5 pt ahead. Prediction stops on pauses and reversals. It is disabled during launches and quits and with Reduce Motion enabled.
- The default target is 60 updates per second. Low Power Mode, 8 GB of memory or less, six or fewer active CPU cores, high thermal pressure or repeated slow reads disable prediction and lower the target to 30. See the [performance tests](Tests/Performance/README.md).
- Launch and quit notifications update the running app list. The app checks the full list every 60 seconds. When icon positions stay fixed, the idle polling interval doubles after 15 seconds and quadruples after 60 seconds. When the Dock moves between displays, the app uses the new coordinates immediately.
- Auto Contrast samples brightness about every three seconds while idle, or five seconds under constraints. When brightness stays steady at every icon, the interval grows to 12 or 20 seconds respectively. Failed captures retry after one second with increasing delays up to 30 seconds. Colors stay stable during motion. Sampling stops when the Dock hides, and periodic checks stop when the screen sleeps.
- Screen Recording permits full-screen access. Auto Contrast captures only a strip 22 pt deep spanning running icons along the Dock edge, independently of position tracking. Images are never saved or sent. No audio is collected.
- With built-in dots enabled, Auto Contrast reconstructs the background from pixels on either side of each dot. Animated or complex backgrounds may leave traces. This step is skipped when built-in indicators are disabled.

## License

MacDockDots uses the [MIT License](LICENSE). Keep the copyright and license notice with copies or substantial portions of the software.

Updates use [Sparkle](https://sparkle-project.org/). The app includes its license at `Contents/Resources/Sparkle-LICENSE`.

[↑ Back to top](#readme-top)

</details>

---

[개인정보 처리방침](PRIVACY.md) · [Privacy Policy](PRIVACY.en.md) · [MIT License](LICENSE)
