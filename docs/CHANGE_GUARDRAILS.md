# 변경 금지·주의 사항

이 문서는 검증된 사용자 기대와 운영 제약을 보존한다. 변경하려면 사용자 승인, 재현 가능한 근거, 회귀 검증을 함께 남긴다.

## 시스템 배경화면 베타

- macOS 26·27에서 사용자가 명시적으로 켠 경우에만 선택 영상을 공유한다. 미완료 잠금 화면 작업, 읽기 오류, 적용 작업 중에는 전환을 허용하지 않는다.
- 확장 모드에서 데스크톱 창 재생, Aerial 준비·자동 적용, 사용자 배경 저장소 수정은 하지 않는다. 이전 방식으로 돌아갈 때 기존 시스템 선택을 임의로 복원하지 않는다.
- 확장에는 전용 디렉터리 읽기만 허용한다. 사용자 라이브러리 전체, 잠금 화면 복구 자료, 네트워크 접근을 추가하지 않는다.

## 사용자 경험

- macOS 27 Apple Aerial의 기본 배치 바이너리 plist `{values: {}}`를 허용한다. 이를 위해 시스템 설정을 미리 수정하거나, 잘못된 placement 및 알 수 없는 제공자·에셋의 검사를 생략하지 않는다.

- ‘비 오는 밤의 창가’와 ‘크리스마스의 창가’는 연중 일반 영상으로 표시한다.
  새 저장소에서만 현지 그레고리력 12월에는 크리스마스, 나머지 달에는 비 오는 밤을
  데스크톱용으로 자동 선택한다. 월이 바뀌어도 선택을 바꾸지 않는다. 기존 저장소와 이관을 마친 저장소에는
  한 번만 목록에 추가하고 사용자의 선택과 일시정지 설정을 유지한다. 같은 영상이
  이미 있으면 기존 항목을 사용한다. v0.5.13에서 삭제한 영상은 당시 제공 기록이 없어 v0.6.0으로
  업데이트할 때 한 번 나타날 수 있다. v0.6.0에서 제공 기록을 저장한 뒤에는 삭제한
  영상을 다시 추가하지 않는다. 직접 선택한 영상은 기존 Native Lock 절차를 따른다.

- 열린 메뉴의 재생 버튼은 사용자 재생 설정에 따라 다음 동작을 표시한다.
  상단 상태와 메뉴 막대 아이콘은 실제 플레이어 상태를 반영하며, 비동기 재개
  후에도 메뉴를 다시 열 필요 없이 갱신한다. 배터리·잠금·절전 정책은 유지한다.

- 설정 창의 빨간 닫기 버튼은 Hikari를 종료하지 않고 설정 창만 숨긴다. 메뉴 막대 아이콘과 앱 기능은 계속 유지되어야 한다. 숨기는 동안에는 UI hierarchy를 해제하고 다음 Settings 열기에서 재구성할 수 있지만, 창의 사용자 관점 동작은 동일해야 한다.
- 메뉴 막대 팝오버만 외부 클릭에 반응해 닫는다. 별도 설정 창은 앱 비활성화나 외부 클릭으로 숨기지 않고 사용자가 빨간 닫기 버튼을 눌렀을 때만 숨긴다.
- 메뉴 막대의 **Settings**를 선택하면 transient 팝오버를 먼저 닫고 별도 설정 창을 연다. 설정 창과 메뉴 막대 근처에 팝오버가 동시에 남지 않아야 한다.
- 메뉴 막대 아이콘은 기존 디스플레이 아이콘 크기를 유지한다. 반짝임은 아이콘을 가리지 않도록 현재의 소폭 위쪽 오프셋만 유지한다.
- 다른 앱에서 Hikari 설정으로 돌아오는 일반 앱 활성화는 배경 창 또는 영상 레이어를 재생성하지 않는다. 실제 잠자기 복귀, 디스플레이 변경, Space 전환만 해당 복구를 시작할 수 있다.
- `Fill`은 화면을 꽉 채우고 가장자리를 잘라낼 수 있는 모드이며, `Fit`은 영상 전체를 보이게 하는 모드다. 두 동작을 혼동해 바꾸지 않는다.
- Hikari 설정은 `General`과 `About`만 제공한다. 모양·재생·관리 영상 라이브러리는 `General`에 두며, 라이브러리는 하나만 유지한다. macOS 26에서는 General의 영상 선택을 즉시 Native Lock Aerial transaction에도 교체하며 별도 Lock Screen 탭이나 Apply 버튼을 두지 않는다. transaction의 Restore·recovery 상태는 복구 경로를 잃지 않도록 General 안에만 조건부로 표시한다. macOS 15의 root catalog 경로는 General 안의 명시적 Apply/Restore를 유지한다.

## 재생·legacy 보존

- Hikari는 화면 보호기와 전역 event-tap 잠금 경로를 제공하지 않는다. 해당 소스와 plist는 `Archive/HikariLegacy`에 보존하며 Hikari target에는 포함하지 않는다.
- 잠금·잠자기·디스플레이·Space 변경 뒤 데스크톱 영상의 재생 상태와 display topology 복구를 유지한다.
- 디스플레이 연결·해제에서 파생된 Space 알림은 건강한 모든 데스크톱 surface를 다시
  만들지 않고 topology와 all-Spaces membership만 확인한다. 디스플레이 전환과 무관한
  실제 Space 변경의 settled surface 복구는 유지한다.
- 다중 디스플레이 데스크톱 wallpaper는 하나의 `AVPlayer`를 화면별 `AVPlayerLayer`로 공유한다. 화면별 독립 디코더·버퍼를 다시 도입하지 않으며, display/Space 복구 때도 공유 player의 재생 위치와 의도를 유지한다.

## 권한·보안·배포

- Hikari는 전역 event-tap 잠금 단축키를 설치하지 않는다. macOS의 Native Lock 경로와 명시적 Restore를 사용한다.
- 현재 다른 앱 컨테이너에 직접 쓰는 저장 방식은 macOS 개인정보 접근 알림의 원인이다. 이 알림을 없애려면 단순 서명 변경이 아니라 App Group 등 공유 저장소 구조로 이전해야 한다.
- Developer ID 서명과 notarization은 배포 정체성을 안정화하지만 TCC 권한을 자동으로 부여하거나 우회하지 않는다.
- ad-hoc 서명으로 앱 정체성이 바뀌면 사용자가 시스템 권한을 다시 부여해야 할 수 있다. 서명 방식을 바꿀 때는 업데이트·권한 흐름을 실제 장비에서 검증한다.
- 문서화되지 않은 macOS wallpaper/aerial 상태를 변경하는 Native Lock은 Hikari의 유일한 제품 경로로 유지한다. Hikari는 일반 `vX.Y.Z` 릴리스의 ad-hoc·비공증 asset으로 제공하며, release notes에는 macOS 15/26 지원 범위와 ad-hoc·비공증 상태를 명시한다. pre-Hikari 전역 event-tap 단축키와 화면 보호기 경로는 `Archive/HikariLegacy`에 보존하되 Hikari 빌드에는 포함하지 않는다.
- native 잠금 화면 실험은 관리자 승인, 변경 전 검증 가능한 백업, 단계별 transaction journal, 조건부 rollback 및 명시적인 제거 경로가 마련되기 전에는 실제 system write를 수행하지 않는다. CI 빌드 성공은 이 root 변경의 런타임 안전성을 보증하지 않는다.
- Native Local의 root 작업은 앱 번들에서 매번 관리자 승인을 받아 실행하는 고정 인자 one-shot 도구로만 수행한다. 상시 daemon, LaunchDaemon 또는 persistent privileged helper로 바꾸지 않는다.
- root-owned legacy catalog write는 확인된 macOS 15 및 manifest schema version 1에서만 허용한다. 새 macOS major version에서는 이 경로를 활성화하지 않는다.
- macOS 26에서 system/user mapping hash가 전혀 없는 구형 macOS 15 transaction은 Native Lock state를 소유하지 않은 실패 기록으로 취급한다. 해당 로컬 journal·staged media는 자동 제거하되, applied hash가 있는 legacy catalog transaction이나 root catalog 파일은 제거·수정하지 않는다.
- macOS 26 Native Lock은 root catalog를 사용하지 않고, 현재 사용자의 `com.apple.wallpaper/aerials` manifest·media store만 transaction으로 변경한다. 적용 전 `entries.json`과 `Index.plist` 원본 bytes를 보관한다. 사용자가 요청한 자동 적용에서는 `Linked`가 아직 없을 때에만, 기존 Apple Aerial manifest의 실제 로컬 asset과 현재 Space/display 식별자로 macOS가 materialize한 topology를 transaction 안에서 준비한 뒤 Hikari asset/category와 `Linked` choice를 적용한다. `Desktop`·`Idle`의 값을 fallback으로 재사용하지 않으며, 다른 도구가 소유한 manifest record는 바꾸지 않는다.
- macOS 26 user Aerial transaction은 manifest/media를 먼저 원자적으로 준비한 뒤 `WallpaperAgent`와 `WallpaperAerialsExtension`을 정지한 상태에서 `Linked` choice를 바꾸고, 재시작 뒤 30초 안정화 동안 모든 `Linked` choice가 Hikari asset ID를 유지하는지 검증한다. 알려진 외부 writer인 `BackdropWallpaper`가 실행 중이면 해당 renderer만 적용 직전에 종료하며, Backdrop의 manifest/media record는 건드리지 않는다. Restore는 원본 bytes가 적용 hash와 맞을 때만 전체 복원하고, 그 외에는 Hikari-owned asset/category/choice만 선택적으로 제거한다.
- macOS 26 `Linked` choice의 `Content.EncodedOptionValues`는 문자열 `$null`로 되돌리지 않는다. 기존 바이너리 placement option을 보존하고, 새 topology를 materialize할 때는 바이너리 plist의 `FillScreen` placement를 기록해 Aerial renderer의 비율 fallback을 피한다. 이 modern placement option을 macOS 15 전체 choice에 확장하지 않는다.
- macOS 26에 넣는 Hikari 영상은 세로 원본을 Aerial renderer에 그대로 전달하지 않는다. 준비 단계에서 Apple Aerial과 같은 16:9 가로 canvas로 aspect-fit 합성하고, 검은 letterbox를 허용하되 non-uniform stretch와 source crop은 금지한다. source preferred transform은 합성 transform에 한 번만 반영한다.
- 16:9 합성의 `AVAssetReaderVideoCompositionOutput` 입력은 identity preferred transform의 중립 `AVMutableCompositionTrack`으로 만든다. 원본 `AVAssetTrack`의 source-space origin을 직접 layer instruction에 전달하거나, 특정 영상에만 맞는 pixel translation 보정값을 넣어 중앙 정렬을 맞추지 않는다.
- 미완료 Native Lock transaction이 있으면 설정에 macOS major 업데이트 전 Restore 경고를 표시한다. `restored` 전에는 새 major version으로의 이동이 안전하다고 안내하지 않는다.
- 사용자 wallpaper index를 바꿀 때는 실행 중인 `WallpaperAgent`를 먼저 정지하고 원자적 교체가 끝난 뒤 종료·재시작한다. 파일을 먼저 쓴 다음 에이전트를 종료하는 순서로 되돌리지 않는다. 재시작 뒤 모든 기존 choice가 같은 transaction asset ID를 유지하는지도 확인한다.
- Native Local의 주기 유지보수는 사용자 wallpaper choice만 읽고 drift가 있을 때만 조정한다. 관리자 승인, privileged helper, system manifest/media 쓰기를 주기적으로 실행하지 않는다. 새 display/Space choice를 자동 적용하기 전에는 exact topology path별 원래 choice를 restore overlay에 먼저 저장하며, 이후 복원은 현재 topology를 보존하는 선택적 병합을 사용한다.
- active Native transaction이 있을 때 앱 시작과 unlock 뒤 `WallpaperAgent`를 한 번 새로 띄워 이전 `WallpaperVideoExtension`의 sample-reader 오류가 다음 잠금까지 남지 않게 한다. 잠금 중 반복 종료하거나 고정 주기로 renderer를 재시작하지 않는다.
- root manifest 적용 뒤 user index를 바꾸기 전에 `idleassetsd`의 SQLite/WAL에 새 transaction asset ID가 인덱싱됐는지 확인한다. 최초 일치만 보고 성공 처리하지 말고 에이전트 재시작 뒤 30초 안정화 구간 동안 모든 choice를 계속 검증한다.
- root manifest·cache transaction 중에는 기존 `idleassetsd`를 먼저 정지하고 작업 종료 시 강제 종료해 launchd가 새 상태로 재시작하게 한다. 실행 중인 서비스와 cache 파일을 동시에 이동하는 순서로 되돌리지 않는다.
- 복원 시 현재 파일이 적용 직후 hash와 같으면 원본 전체를 복원하고, 외부 변경이 있으면 Hikari가 소유한 asset/category/choice만 선택적으로 제거한다. hash가 다른 media/preview 파일은 자동 삭제하지 않는다.
- backup, transaction journal, active marker 및 원자적으로 교체한 system/user 파일은 파일과 상위 디렉터리의 `fsync`가 성공한 뒤에만 다음 phase로 진행한다.
- Native Local의 user support root와 transaction staging은 현재 사용자 전용 권한으로 유지한다. system playback copy는 macOS 서비스 접근 때문에 root 소유 0644이며 활성 중 같은 Mac의 다른 로컬 계정이 읽을 수 있다는 고지를 유지한다. 복원은 hash가 일치하는 system copy만 제거한다.
- Hikari의 canonical 사용자 저장소는 `~/Library/Application Support/Hikari`다. pre-Hikari 일반·Native Local 저장소는 런타임 compatibility table로만 찾고, 첫 실행에 콘텐츠·설정·아이콘·transaction을 idempotent하게 병합한 뒤 원본을 삭제하지 않고 `.archived` 인접 경로로 이동한다. canonical 파일과 충돌하는 경우 canonical 파일을 보존한다.
- 신규 제품·모듈·타깃·타입·bundle·저장소·문서·archive 이름에는 Hikari casing만 사용한다. pre-Hikari 데이터 식별자는 마이그레이션과 기존 macOS 15 transaction Restore에 필요한 runtime-only 호환 값으로만 유지한다.
- 일반 CI는 Hikari만 빌드·테스트한다. PR의 macOS 15/26 매트릭스에서는 대표 `macos-15` runner에서 Debug build/test를 기본으로 실행한다. 버전 설정이나 배포 워크플로가 바뀌는 PR에는 아래의 Release 패키징 검사도 적용한다. `main` push와 정상 `vX.Y.Z` tag는 `macos-15`, `macos-15-intel`, `macos-26`, `macos-26-intel`에서 전체 build/test를 실행한다. tag에서는 Hikari bundle 검사도 실행한다. 정상 tag에서만 Hikari ad-hoc asset과 checksum을 패키징·업로드·릴리스하며, 별도 `hikari-v*` release channel은 만들지 않는다. release coverage는 네 runner 결과를 각각 Codecov flag로 올린다.
- macOS 27에서는 읽을 수 있는 Aerial 스키마만으로 Native Lock 쓰기를 허용하지 않는다. 기존 변경 기록과 백업은 보존하며, Apply·Restore·유지보수·renderer refresh는 검증된 backend가 있어야 실행한다. 지원 OS와 저장소 형식의 검증을 각각 유지한다. 0.5.3은 사용자의 명시적 활성화 요청으로 분리된 userAerials27 backend를 배포한다. 기능 활성화와 실기기 검증 완료를 혼동하지 않으며, 저장소·소유권·백업 hash·생성 OS 검사를 생략하지 않는다.
- 기존 macOS 15/26 runner 정책에 더해 코드가 바뀐 PR, main 및 정상 태그는 정식 `xcode-27` ARM64 runner에서 빌드·테스트한다. 이 job은 배포 대상 15.0 및 앱·helper의 Universal slice를 확인하며, 기존 release asset과 네 Codecov flag를 사용한다는 배포 정책을 유지한다.
- 버전 설정 또는 배포 워크플로가 바뀐 PR은 macOS 15 ARM64의 Release 패키징도 검증한다. 실제 portable ZIP을 만들기 전에 앱·helper에 ARM64와 x86_64가 모두 있고 각 최소 OS가 15.0인지 확인한다. PR 산출물은 Actions에 보관하며 GitHub Release 게시에는 정상 태그를 사용한다.
- macOS 26/27 user Aerial 신규 사본은 실제 temporal sample-group 검증을 통과해야 한다. 구형 26 Main10-only 사본은 새 사본의 준비가 성공한 뒤 기존 Restore/Apply 경로로만 교체한다. 변환 실패·취소를 이유로 active transaction이나 백업을 지우지 않는다. 코드 PR의 추가 26 ARM64·Intel media 검사는 하드웨어 encoder 부재에 따른 skip과 실제 인코딩 통과를 구분한다.
- 같은 system wallpaper/aerial 저장소를 수정하는 다른 도구와 native 잠금 화면 실험을 동시에 실행하지 않는다.

## 릴리스

- 이미 push한 태그는 이동하거나 재사용하지 않는다. 후속 수정은 새 버전과 새 태그로 릴리스한다.
- 릴리스 전에 `project.yml`의 마케팅 버전, 태그, `ReleaseUpdateService`의 GitHub release JSON 해석과 portable ZIP/checksum 앱 업데이트 흐름을 함께 점검한다. Hikari target은 화면 보호기 bundle을 설치·갱신하지 않으며, pre-Hikari 화면 보호기 갱신 구현은 `Archive/HikariLegacy`에만 보존한다.
- Hikari의 정상 release 버전은 `MARKETING_VERSION`과 `CURRENT_PROJECT_VERSION`으로 관리한다. `vX.Y.Z` tag는 `MARKETING_VERSION`과 정확히 일치해야 하며, 로컬 빌드·Xcode 빌드·CI bundle plist·release asset의 Hikari 버전이 모두 일치해야 한다.
- Updater는 `Hikari.app`, Hikari bundle identifier, Hikari executable, `Hikari-macOS-portable.zip`, SHA-256 checksum 및 ad-hoc code signature를 검증한다. Native Lock transaction이 `restored`가 아니거나 storage migration이 실패한 동안에는 앱 교체 helper를 실행하지 않는다. 2026-11-14 사용자의 자동 복원 요청에 따라, 지원되는 미완료 transaction은 업데이트 확인창에서 복원 과정을 고지한 뒤 다운로드·검증까지 허용하고 앱 교체 직전에 기존 Restore 엔진으로 복원한다. 복원 실패·취소, journal 읽기 오류, 미지원 OS/backend, storage migration 실패는 교체를 계속 차단하며 백업·hash·소유권·OS provenance 검사는 생략하지 않는다. 업데이트 중 Apply·유지보수·renderer refresh가 복원과 경쟁하지 않게 한다.
