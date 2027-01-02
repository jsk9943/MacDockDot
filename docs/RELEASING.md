# MacDockDots 업데이트 배포

앱은 [GitHub 최신 정식 릴리스의 appcast.xml](https://github.com/jsk9943/MacDockDot/releases/latest/download/appcast.xml)을 읽고 설치된 앱보다 빌드 번호가 높은 버전을 찾습니다. [GitHub의 최신 릴리스 링크](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases)를 사용하므로 별도 서버나 GitHub Pages, 앱에 넣을 토큰은 필요 없습니다. 브랜치에 코드를 푸시하는 것만으로는 업데이트가 배포되지 않습니다.

## 최초 설정과 키 관리

- 배포용 Mac의 로그인 키체인에 계정 이름 `local.macdockdots.app`으로 Sparkle EdDSA 개인키를 보관합니다. 앱에는 `Info.plist`의 `SUPublicEDKey` 공개키만 들어갑니다. 빌드 13에 대응하는 키는 이미 생성했습니다.
- [Sparkle 키 관리 안내](https://sparkle-project.org/documentation/)에 따라 개인키를 안전하게 백업하세요. 배포 Mac을 바꿀 때는 같은 계정 이름으로 원래 키를 복원하세요. 개인키를 저장소나 릴리스에 올리지 마세요. 새 키로 교체하면 기존 앱이 업데이트를 신뢰할 수 없습니다.
- 앱 서명에는 로그인 키체인의 `MacDockDots Release Signing` 자체 서명 인증서와 개인키를 사용합니다. Sparkle의 업데이트 서명 키와 별개입니다. 인증서와 개인키를 키체인 접근에서 암호로 보호한 .p12로 내보내 안전하게 보관하세요. 배포 Mac을 옮길 때는 이 파일을 복원합니다. 같은 이름으로 새 인증서를 만들어도 서명은 달라집니다.
- [배포 서명 검사](../scripts/signing.zsh)는 공개 인증서의 지문, 유효 기간, Bundle ID와 macOS 앱 식별 조건을 검사합니다. 배포 키를 찾을 수 없으면 중단합니다. 일반 `./build.command`와 `./package.command`는 기본적으로 임시 서명을 사용하므로 정식 업데이트에 쓰지 마세요.
- 자체 서명은 Apple의 Developer ID 서명이나 공증을 제공하지 않습니다. macOS의 첫 실행 차단이나 권한 재승인이 발생할 수 있습니다. 특히 임시 서명에서 처음 전환하는 사용자는 다시 승인해야 할 수 있습니다. 사용자의 인증서 신뢰 설정은 변경하지 않습니다.

## 자동 업데이트 시험

- `Tests/Updates/automatic.command`는 독립적인 테스트 앱 두 개를 같은 인증서로 서명합니다. 임시 EdDSA 키와 로컬 서버를 사용해 Sparkle이 DMG를 내려받고 설치해 재실행하는지, 이전 설정을 읽는지 확인합니다.
- `Tests/Updates/automatic.command --from-adhoc`는 임시 서명에서 자체 서명으로 바뀌는 최초 업데이트의 설치와 설정 유지를 시험합니다. 기존 권한 유지 여부는 검사하지 않습니다.
- `Tests/Updates/automatic.command --permissions`는 추가로 첫 빌드에서만 Dock 접근 및 화면 기록을 요청합니다. 테스트 앱 이름은 MacDockDotsTest입니다. 재실행한 빌드가 Dock 아이콘 목록을 읽고 화면 기록 사전 검사를 통과해야 성공합니다. 화면 이미지는 저장하지 않습니다. 로그와 테스트 앱은 출력된 테스트 폴더에 있습니다. 인증 대기 시간은 최대 15분입니다. Dock만 허용해도 실제 접근이 거부되면 [권한 안내](../README.md#dock이-접근을-거부하는-경우)를 참고하세요. 시험이 끝나면 시스템 설정에서 해당 테스트 앱의 두 권한을 제거하세요. 실제 MacDockDots의 권한은 변경하지 마세요.

## 버전마다 할 일

1. `Info.plist`의 `CFBundleShortVersionString`과 `CFBundleVersion`을 올립니다. 1.5.3 임시 서명판은 빌드 16, 자체 서명판은 빌드 17, 일회성 권한 안내를 포함한 자체 서명판은 빌드 18입니다. 이미 배포한 빌드 번호는 재사용하지 마세요.
   - [ReleaseNotes.json](../Resources/ReleaseNotes.json) 맨 앞에 새 버전을 추가합니다. 기존 항목을 복사한 뒤 `version`을 앱 버전과 맞추고 `ko`와 `en`에 제목(`title`)과 변경 사항(`changes`)을 같은 순서로 작성하세요.
   - 커밋 내용을 바탕으로 사용자가 체감할 변경 사항을 정리하세요. 이 파일은 앱의 오프라인 업데이트 내역에만 사용됩니다. `./build.command --test`로 최신 버전, 순서, 중복 및 번역 누락을 검사할 수 있습니다.
   - GitHub 릴리즈 노트와 앱 내 업데이트 내역의 한국어·영어 본문에는 링크, URL, SHA 해시값을 넣지 마세요. 직접 설치 방법은 릴리스에 첨부된 DMG를 기준으로 안내하세요.
2. 변경 사항을 확인하고 아래 명령을 프로젝트에서 실행합니다. 업데이트 테스트는 임시 키와 로컬 서버를 사용합니다. 배포 시 키체인이 요청하면 Sparkle 서명 도구의 접근을 허용하세요.

   ```sh
   ./Tests/Updates/check.command
   ./package.command --release
   ```

3. 빌드한 소스를 저장소에 반영하고 [새 GitHub 릴리스](https://github.com/jsk9943/MacDockDot/releases/new)를 만듭니다. 해당 커밋에 정확히 `v버전` 형식의 태그를 지정하세요. 1.5.3의 태그는 `v1.5.3`입니다. 태그가 다르면 서명된 목록의 DMG 주소가 맞지 않습니다.
4. `dist/v1.5.3/build-18/`의 `MacDockDots-1.5.3-arm64.dmg`와 `appcast.xml`을 한 릴리스에 함께 첨부합니다. 다음 버전에서는 해당 버전의 폴더와 DMG를 사용하세요. 파일을 수정하거나 이름을 바꾸지 마세요. 프로젝트 루트의 테스트용 DMG를 섞어 쓰면 서명 검증이 실패할 수 있습니다.
5. 사전 릴리스 옵션을 끄고 **Set as the latest release**를 선택해 공개합니다. 이 단계 전에는 최신 릴리스에 목록이 없어서 앱의 확인 요청이 실패할 수 있습니다. 이후에도 최신으로 지정하는 릴리스에는 항상 두 파일이 있어야 합니다.
6. 공개 후 아래 명령으로 두 첨부 파일이 로컬 배포본과 일치하는지 확인합니다. 해당 버전의 앱에서 **업데이트 확인…**을 눌러 최신 상태가 표시되는지 확인합니다. 다음 릴리스부터는 이전 빌드가 설치된 테스트용 Mac에서 설치와 재실행까지 확인합니다.

   ```sh
   (
     set -e
     version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
     build=$(plutil -extract CFBundleVersion raw Info.plist)
     dir="dist/v$version/build-$build"
     base=https://github.com/jsk9943/MacDockDot/releases
     dmg="MacDockDots-$version-arm64.dmg"
     work=$(mktemp -d)
     trap 'rm -rf "$work"' EXIT
     curl -fsSL "$base/latest/download/appcast.xml" -o "$work/appcast.xml"
     curl -fsSL "$base/download/v$version/$dmg" -o "$work/$dmg"
     cmp "$dir/appcast.xml" "$work/appcast.xml"
     cmp "$dir/$dmg" "$work/$dmg"
     swift scripts/verify-update.swift Info.plist "$work/appcast.xml" "$work/$dmg"
   )
   ```

업데이트 기능이 없는 설치본은 처음 한 번 직접 교체해야 합니다. 1.5.0 빌드 13부터 메뉴 막대에서 수동 확인을 사용할 수 있고, 설정의 **업데이트** 탭에서 자동 확인과 자동 설치를 켤 수 있습니다.
