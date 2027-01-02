# 실패한 접근과 해결 기록

재시도하기 전에 이 문서를 확인한다. 실패한 접근은 다시 적용하지 말고, 전제가 달라진 경우에만 근거와 함께 재검토한다.

## 2027-01-02 시스템 배경화면 전환과 재생 표시

- 일시정지와 재개를 연속으로 기록하면 확장이 마지막 값만 읽고 교체 전 파일에 잠금을
  유지했다. PlaybackSmoke --play에서 같은 선택으로 돌아온 뒤 신호 감지가 시간 초과했다.
  장치와 inode를 비교해 교체된 파일의 신호를 다음 프레임에서 다시 획득하도록 수정한 뒤
  같은 플레이어 항목으로 신호가 복구되는 것을 확인했다.
- 확장 사용 설정만으로 창을 닫으면 macOS에서 선택을 마치기 전에 기존 재생이 끊긴다.
  macOS 27.2.1에서 확인한 배경화면 저장소의 데스크톱 선택과 확장의 실제 프레임 출력을
  함께 확인한다. 설정 목록의 미리보기와 화면 보호기만 선택한 상태는 전환 조건에서 제외한다.
- macOS가 기록한 Hikari 선택의 Files에는 번들 MidnightWindow.mp4가 들어 있었다.
  새 설정 모델은 한 번 읽은 선택에서 영상과 정지 이미지 경로를 함께 가져온다.
  기존 시스템 설정의 캐시 갱신 시점은 실기기 추가 확인이 필요하다.
- 개발 도구 샌드박스 안에서 PlaybackSmoke --play가 첫 프레임을 기다리다 시간 초과했고
  iconutil이 Invalid Iconset을 반환했다. 같은 입력으로 호스트의 미디어 서비스와
  iconutil을 사용해 두 검사를 통과했다. 확장과 같은 읽기 전용 권한으로 서명한 별도
  앱에서도 재생 신호 획득·감지·해제를 확인했다.

## 2027-01-01 v0.7.4 (44) — v0.7.3 잠금 화면 변경 확인과 복귀 시점 개선

- 잠자기 복귀 경로만 잠금 해제까지 보류해도 별도 Space 알림은 잠금 중에 레이어를
  교체했다. 모의 알림에서 약 0.85초 뒤 Space 교체, 해제 뒤 다시 wake 교체가 발생했다.
  잠금 해제 시 연속 예약한 두 번째 상태 갱신이 첫 예약을 취소하기도 했다.
- 디스플레이 구성 추적은 유지하고 Space와 wake의 레이어 교체를 한 번으로 합쳤다.
  같은 모의 순서에서 해제 알림부터 상태 콜백까지 약 480ms에서 127ms로 줄었다.
  실제 첫 프레임 표시 시간이나 잠금 화면 진입 시간을 측정한 값은 아니다.
- Aerial 적용 후 30초 검증이 끝날 때 갱신 요청을 일괄 취소하면, 새 매핑을 쓴 뒤
  잠금을 해제하면서 생긴 요청과 2초 대기 기한까지 사라졌다. 이전 요청을 정리하는 시점을
  매핑 교체 직후로 옮겼다. 검증 중 다시 선택한 영상과 진행 상태를 설정에 표시한다.
  기존 검증 기간과 잠금 중 렌더러 재시작 금지는 유지한다.
- macOS 27.2.1에서 앱 선택, 두 Linked 항목, 선택된 카탈로그와 미디어 해시,
  WallpaperAerialsExtension이 연 파일이 일치했다. 어느 프레임을 실제로 표시했는지는
  파일 상태로 판단할 수 없다. 화면이 없는 환경에서는 번들 영상도 AVPlayerLayer 연결 시
  디코더 오류가 발생해 실제 기기에서 영상 교체 직후 잠금 → 해제 → 재잠금 확인이 필요하다.
- Command Line Tools의 기본 27.2 SDK에는 SwiftUI 매크로가 없어 26.5 SDK로 앱을
  컴파일했다. XCTest가 없어 별도 실행 파일로 모의 알림 9개 시나리오와 갱신 일정
  6개 검사를 확인했다. Xcode 테스트 전체와 실기기 검증은 남아 있다.

## 2026-12-22 v0.7.1 배포 중 GitHub 호스팅 실행기 배정 실패

- GitHub에서 macOS 27의 main 검사와 macOS 26 ARM64의 태그 검사가 실행기를 배정받지 못해
  빌드 전에 취소됐다. 이때 CI Gate도 실패하고 태그의 릴리스 게시 단계는 건너뛰었다.
- 작업 주석에서 실행기 배정 실패를 확인한 뒤 같은 실행의 취소된 작업만 재시도했다.
  코드와 태그를 변경하지 않고 다섯 환경 검사 및 자동 게시를 마쳤다.

## 2026-12-22 시스템 배경화면의 회전 정보와 영상 출력

- macOS 27.2.1에서 번들 영상의 트랙에 90도 회전 정보만 넣고 재인코딩 없이 내보냈다.
  `AVPlayerItem.presentationSize`는 2160×3840이었지만 확장의 `AVPlayerItemVideoOutput`이
  전달한 버퍼는 3840×2160이었다. 화면 맞춤 옵션만으로는 방향이 바뀌지 않는다.
- 트랙 변환이 있을 때만 `AVVideoComposition`을 사용했다. 같은 출력 경로에서 세로 사본은
  2160×3840, 원본은 3840×2160이었다. 포스터에 별도 회전을 적용하지 않는다.
- 제한된 셸에서는 두 파일 모두 AVFoundation -11821로 디코딩에 실패했다. macOS 미디어
  서비스에 접근할 수 있는 환경에서 실제 프레임을 확인했다. CI의 일반 검사는 디코더 없이
  합성 크기와 선택 변경을 확인한다. 실제 프레임 검사는 `PlaybackSmoke`의 `--play` 옵션을 쓴다.

## 2026-12-09 별도 Wallpaper Extension의 번들 및 목록 응답

- macOS 27.2.1에서 명시적인 `CFBundlePackageType` 없이 만든 검증 앱은 PluginKit이 소속 앱을 인식하지 못했다. 호스트에 `APPL`, 확장에 `XPC!`를 지정하자 동일한 ad-hoc 서명으로 등록과 실행이 성공했다.
- 배경화면 그룹에서 `sortID`를 생략하면 시스템의 디코더가 목록 응답을 거부했다. 필드를 필수 값으로 선언하고 실제 `WallpaperExtensionKit`을 불러오는 검사를 추가했다. 수정 후 시스템 설정에 Hikari의 기본 영상 한 개가 표시됐고, Sequoia에서 전환한 뒤 확장이 영상 프레임을 그렸다.

## 2026-12-08 설치 재개 시 기본 영상의 제공 기록 누락

- 설치 대기 중 라이브러리 파일을 발견하면 대기 표시만 지우고 종료하던 경로가 있었다.
  사용자가 만든 목록에는 기본 영상이 한 실행 늦게 나타났고, 이미 기본 영상을 담은
  목록에서는 제공 기록이 빠져 사용자가 삭제해도 다음 실행에서 다시 나타날 수 있었다.
- 복구하는 실행에서 대기 중인 영상 ID가 목록에 있으면 제공 기록을 저장한다. 사용자가
  다른 목록을 만들었으면 선택과 재생 설정을 보존하면서 기본 영상을 한 번 제공한다.
  두 경로 모두 제공 기록 저장이 끝난 뒤 대기 표시를 지운다.

## 2026-12-06 기본 영상 복사 실패 후 재시도

- 첫 구현에서는 영상과 설정을 임시 저장소에 모두 쓴 후 사용자 저장소로 옮겼다.
  복사 실패 뒤 앱이 빈 저장소를 만들면 다음 실행이 기존 사용자로 판단해
  재시도하지 못하는 경로를 PR 리뷰에서 확인했다.
- 새 저장소를 만들 때 선택 ID와 설치 대기 기록을 함께 저장한다. 영상과 썸네일을
  준비한 다음 목록을 마지막으로 옮긴다. 대기 기록과 선택이 일치하고 목록이
  없을 때만 재시도한다. 실패 후 사용자가 만든 목록과 설정을 보존한다.

## 2026-12-06 반복 재생 시 열린 메뉴의 버튼 갱신 지연

macOS 27.2.1에서 `e7498b0` 기반 Release 진단 앱으로 조사했다. 선택된
3840×2160 H.264 영상과 설정을 복사해 독립된 저장소에서 음소거로 재생했다.
진단 앱은 시스템 상태 감시와 잠금 화면 적용을 시작하지 않았다. 열린 팝오버의
버튼 중앙에 앱 내부 마우스 누름·놓기 이벤트를 보냈다. 입력 간격 350ms에서
4쌍, 100ms에서 8쌍, 50ms에서 12쌍, 1초에서 1쌍을 연속 실행했다.

- 기존 코드에서 입력 50건 모두 버튼 동작에 도달했다. 입력부터 플레이어가
  일시정지 상태가 될 때까지 중앙값은 4.5ms, 재생 상태가 될 때까지는 16.2ms
  (최대 35.9ms)였다. 재개 25건 모두 다음 입력 또는 관찰 종료 시점까지 버튼이
  ‘배경화면 일시정지’로 갱신되지 않았다. 마지막 재개 후 1초 동안에도 그대로였다.
- `AppModel.reconcilePlayback()`은 재생을 요청하면서 메뉴에 변경을 알린다.
  이때 `VideoRenderer.isPlaying`은 아직 false일 수 있다. 이후 AVPlayer 관찰
  콜백에서 값이 바뀌어도 메뉴가 관찰하는 `AppModel`로 알림이 전달되지 않는다.
  진단 앱에서 렌더러의 `$isPlaying.removeDuplicates()` 변경을 모델의
  `objectWillChange`로 전달하자 재개 25건 모두 버튼이 갱신됐다
  (입력부터 중앙값 14.3ms, 최대 27.4ms).
- 별도 실험에서 `togglePlayback()`을 직접 호출하고 `play()`만
  `playImmediately(atRate: 1)`로 교체해도 재개 48건 모두 메뉴가 갱신되지
  않았다. v0.5.12는 재생 API를 유지하고 상태 알림을 모델에 전달한다.
  버튼에는 사용자가 선택한 재생 설정에 따라 다음 동작을 표시한다.

플레이어 상태와 재생 시각을 약 2ms 간격으로 읽고 SwiftUI가 버튼 문구를
계산한 시각을 기록했다. 모니터에 실제로 새 프레임이 표시된 시각은 측정하지
않았다. 이 결과로 확인된 범위는 열린 메뉴의 갱신 누락이다.

## 2026-11-26 메뉴 막대 아이콘의 재생 미리보기

사용자 지정 그림을 기본 모니터 안에 넣어 보았으나 실제 재생 표시와 달라 되돌렸다.
설정의 기본 아이콘은 메뉴 막대와 같은 뷰로 재생 중의 모니터와 작은 반짝임을 그린다.
사용자 지정 칸에 드롭다운 메뉴를 붙였으나 이미지 선택까지 클릭이 한 번 더 필요했다. 두 칸 모두 `+` 버튼을 누르면 파일 선택 창을 바로 열도록 변경했다.

## 2026-11-22 runner 기본값에 의존한 Release 아키텍처 선택

- v0.5.8 태그 CI의 서명과 checksum 검사는 성공했으나 실제 ZIP에서 앱과
  helper 모두 ARM64만 확인됐다. 테스트 행렬이 Intel에서 통과해도 별도
  Release 산출물에 Intel이 포함된다는 보장은 없다.
- 배포 빌드는 generic macOS 목적지와 두 아키텍처를 명시하고, 압축 전에
  앱·helper의 두 아키텍처와 각 최소 OS를 검사한다. 패키징 입력이 바뀐 PR에서
  같은 단계와 아카이브 생성을 미리 검증한다.

## 2026-11-21 일반 decode 성공만으로 Native Lock 전환 적합성을 판단

- 임시 H.264 passthrough와 Main10-only 사본은 EOF/reopen과 decode를 3회 모두 통과했지만,
  실제 CoreMedia temporal 정보는 0/60프레임이었다. temporal 사본만 60/60이었다.
  일반 재생 성공을 unlock ramp-down이나 다음 잠금의 정상 동작으로 기록하지 않는다.
- 기존 MOV group 존재 검사만으로 frame별 attachment를 검증했다고 가정하지 않는다.
  hardware encoder 회귀 검사에 실제 sample별 정보와 3회 EOF/reopen을 추가했다.
- CodeRabbit이 진단 JSON의 고정된 `current 27 host` 제한 문구가 실제 15 CI의 `hostOS`와
  불일치함을 지적했다. 같은 실제 host 문자열을 두 필드에서 사용하도록 수정하며,
  일반 reader 점검과 실제 Native Lock 전환 검증의 차이는 유지한다.
- 최초 일회 진단은 coverage가 켜진 Debug static framework를 링크해
  `___llvm_profile_runtime`에서 실패했다. profiling runtime을 링크해 실행한 뒤,
  저장하는 재현 도구는 실제 Core 네 파일을 직접 컴파일하도록 해 그 의존성을 제거했다.
- 새 임시 leaf의 symlink 해석이 완료되지 않아 안전 경로 guard가 정상 출력을 거부했다.
  기존 부모를 먼저 해석하고 경계가 있는 임시 prefix를 검사한다. 인자 누락·기존 출력·
  일반 경로·symlink escape 거부와 원본 hash 보존을 확인했다. zsh의 예약 변수 `status`를
  사용한 첫 거부 검사 집계는 `audit_exit_code`로 수정해 재실행했다. 제품 오류로 집계하지 않는다.
- [점검 결과와 재현 절차](NATIVE_LOCK_MEDIA_AUDIT_2026-11-21.md)를 남겼다.

## 2026-11-21 macOS 26 빠른 재잠금을 timer 문제로만 추정

- 사용자 재현 조건은 0.5.7, Tahoe 26.6.2/M4 Pro, 해제 후 1초 이내 재잠금이다.
  두 번째 잠금 화면만 계속 검고, 해제하면 데스크톱은 정상이다. 2초 refresh는
  재잠금에서 취소되므로 timer가 실행돼 화면을 깨뜨렸다고 단정하지 않는다.
- 기존 코드가 temporal 정보를 27 전용으로 한정한 점을 확인했다. 실제로는 외부
  encoder 실험이 26.4.1에서 같은 다음 잠금 실패와 temporal 인코딩 결과를 보고했다.
  이는 26.6.2 실기기 로그와 구분하며 [증거·후보 변경](NATIVE_LOCK_BLACK_SCREEN.md)에 기록했다.
- 26도 기존 temporal encoder와 검증을 사용한다. content ID만으로 기존 active 영상의
  형식까지 최신이라고 보던 early return을 제거하고, 새 사본 준비가 성공한 뒤에만
  기존 Restore/Apply로 교체한다. 활성 media/backup 덮어쓰기나 지연 단축으로 우회하지 않는다.
- 새 후보의 fixture/인코딩 검증과 26 잠금 화면의 실제 해결 여부는 별도로 기록한다.

## 2026-11-15 아이콘 타일의 padding만 맞춘 뒤 남은 간격 차이

- 0.5.5에서 두 아이콘 선택 영역의 padding과 모서리 반경을 같게 했지만, 앱 아이콘은
  고정 간격 HStack, 메뉴 막대 아이콘은 adaptive grid로 남아 있었다. 겉 테두리 값만
  통일해도 부모 배치와 preview·제목 영역이 다르면 아이콘 사이 간격은 같아지지 않는다.
- 두 영역에 같은 HStack 간격과 공용 타일 폭·preview 영역·두 줄 제목 공간을 적용한다.
  메뉴 glyph를 확대하거나 실제 status item 크기를 바꿔 간격을 보정하지 않는다.
- 컴파일 확인과 실제 화면의 시각 확인은 별도로 기록한다.

## 2026-11-14 영상 변환 취소의 worker 전파

- 기존 private cache 변환은 `Task.detached(...).value`를 기다리고 26에서는 GCD writer
  callback을 사용했다. 호출 task 취소만으로 detached worker와 callback의 취소 여부를
  판단할 수 없으므로, UI에서 task handle만 제거하는 방식은 사용하지 않았다.
- lock으로 보호한 `VideoPreparationControl`을 공유하고 writer backpressure 및 최종 대기에도
  취소를 확인한다. 26의 producer는 하나의 background loop로 관리하며 27의 temporal
  callback도 같은 신호를 읽는다. 취소된 preview/reader의 다른 오류는 cancellation으로
  정규화해 실패 경고로 표시하지 않는다. worker 정리가 끝나야 재시도를 허용하고 원자적
  cache 게시 전에 다시 취소를 확인한다. 이 경로의 실기기 실행 결과는 아직 기록하지 않았다.

## 2026-11-14 업데이트 버튼의 Native Lock 사전 차단

- 미완료 transaction을 이유로 업데이트 버튼 자체를 막아 수동 Restore를 요구했다.
  안전 정책은 지켰지만 사용자가 업데이트를 진행할 방법을 찾기 어려웠다.
- 사용자의 자동 복원 요청에 따라 다운로드·검증 후, 앱 교체 직전에 기존 throwing Restore를
  호출한다. 수동 Restore UI 함수는 오류를 내부에서 소비하므로 업데이트에서 직접 호출하지
  않고 공통 throwing 경로를 분리했다. 복원 오류가 helper 실행으로 이어지지 않게 한다.
- 버튼의 disabled 조건만 제거하거나 다운로드 전부터 복원하는 방식은 사용하지 않는다.
  최종 교체 guard, backup/hash/OS 검증을 유지하고 업데이트 중 자동 Apply·유지보수를 차단한다.
- 로컬 build의 기본 개발자 경로가 CommandLineTools여서 `xcodebuild`가 시작하지 못했다.
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`를 명령에 지정해 build를 완료했다.

## 2026-11-14 활성화 요청과 배포 gate의 불일치

- 0.5.2는 로컬 27 검증 앱과 달리 배포 gate가 꺼진 채 게시됐다. 사용자는 활성화된
  버전을 원한다고 명시적으로 정정했다. 게시한 0.5.2 태그와 asset은 바꾸지 않는다.
- 0.5.3에서 분리된 userAerials27 backend를 기본 활성화한다. 실기기 검증 완료를
  뜻하는 기존 flag 이름을 제품 활성화 이름으로 바꿔 미검증 결과를 검증된 것으로
  표현하지 않는다. schema/index·소유권·백업·hash·OS provenance 검사와 복원 정책은 유지한다.
- 실제 반복 잠금 정상 결과를 받지 않았다는 기록은 보존한다. 기능 제공과 완전 호환
  선언을 구분하고, 기본 활성화·잘못된 schema/index 거부를 임시 fixture로 검사한다.

## 2026-11-14 unlock 타이머만으로 안정화 대기를 보장한 접근

- 새 temporal 영상에서도 단축키 잠금의 검은 화면이 재보고됐다. 캡처 구간에는
  Code=4가 없었지만 실제 마지막 unlock 약 0.65초 뒤 renderer refresh가 있었다.
- 이전 unlock timer가 잠금 중 pending Boolean을 남기고, 다음 unlock의 2초 timer가
  끝나기 전에 주기 유지보수가 이를 소비할 수 있었다. timer sleep만으로 모든
  실행 경로의 안정화 대기를 보장한다는 가정은 잘못됐다.
- 모든 유지보수가 마지막 unlock의 monotonic deadline을 확인하고 잠금 알림은 이전
  timer·요청을 취소하게 했다. 새 session snapshot도 프로세스 제어 직전에 확인한다.
  fake notification center와 clock 값으로 재현하며 실제 시스템 잠금 알림을 보내지 않는다.
- 이는 확인된 timing 결함의 수정이며 검은 화면 전체 원인 규명이나 실기기 해결 확인을
  뜻하지 않는다. 당시에는 27 지원 gate와 미릴리스 상태를 유지했고, 이후 명시적
  사용자 요청으로 0.5.3 제품 활성화를 별도로 결정했다.

## 2026-11-14 Main10-only 사본의 잠금 해제 뒤 지속 검은 화면

- 실제 사용자 반복 잠금에서 지속 검은 화면이 보고됐다. 렌더러 로그의 ramp-down
  Code=4와 활성 MOV의 tscl/tsas 누락을 확인했다. Index/manifest hash와 파일 열림만으로는
  재생 성공을 판단하지 않는다. unlock 재시작은 다음 잠금을 회복할 수 있으나 metadata를
  추가하지 못하므로 주기 재시작이나 2초 지연 축소로 우회하지 않는다.
- 27 사본만 공개 BaseLayerFrameRate를 사용하는 VideoToolbox Main10 계층 인코딩으로
  분리하고, MOV description과 mapping을 검사한 뒤 새 cache version으로 게시한다.
  26 encoder/cache와 원본 데스크톱 영상, 영상 길이는 유지한다.
- 실제 적용 파일에도 tscl/tsas description과 compact mapping이 생성됨을 독립 parser로
  확인했다. 실제 반복 잠금 결과가 오기 전 완전한 해결이나 릴리스 준비 완료로 기록하지 않는다.
  [조사 기록](NATIVE_LOCK_BLACK_SCREEN.md)을 참고한다.
- CI의 hardware encoder 유무 확인에 존재하지 않는 encode 지원 조회 함수를 사용한
  테스트 컴파일 오류를 수정했다. decode 지원 여부로 대신 추측하지 않고, 실제 required
  encoder 생성의 kVTCouldNotFindVideoEncoderErr만 명시적으로 skip한다. 다른 실패는 실패로 남긴다.

## 2026-11-14 macOS 26 bootstrap 기록의 선택 복원 누락

- CodeRabbit 후속 리뷰에서 원본 Index에 Linked가 없는 26 bootstrap transaction은
  forceSelective 복원 시 대체할 원본 choice가 없어 소유 asset이 남는 것을 확인했다.
  기존 guard가 공유 파일 쓰기 전에 차단하므로 손상은 없지만 27 복원이 불가능했다.
- journal에 materialized hash가 있고 원본 Linked가 없는 경우만 별도로 처리한다.
  대체되지 않은 소유 choice를 제거하고 현재 topology·외부 choice를 유지한다.
  비어 있는 Hikari 생성 Linked는 제거하며 누락된 원본 Desktop/Idle와 Type만 복구한다.
  인식할 수 없는 container metadata는 삭제하지 않고 복구 상태를 유지한다.
- 임시 저장소 회귀 테스트로 bootstrap → Apply → 외부 topology 변경 → 선택 Restore를
  확인했다. 검증된 Apple 원본 choice를 새로 만들거나 이전 Index 전체를 replay하지 않는다.
- 추가 경계: Hikari 선택 적용 전 Apple seed만 남은 중단 기록은 소유 choice가 아니므로
  27 선택 Restore의 완료 처리를 거부한다. 원래 26의 exact-hash Restore만 허용하고,
  공유 파일과 journal은 변경하지 않는 회귀 테스트를 추가했다.

## 2026-11-13 macOS 27 기본 잠금 화면이 유지된 실제 실패

- 사용자 cache의 schema 1과 54/54 Linked 선택이 30초 유지된 것만으로 실제 렌더러가
  그 catalog를 사용한다고 판단할 수 없었다. 사용자 잠금 검증은 기본 화면으로 실패했다.
  로그는 fallback catalog 로딩, 열린 파일은 Golden Gate.mov를 나타냈다. 시스템 번들의
  실제 catalog는 schema 2였다. 실패 transaction과 로그를 보관한 뒤 Restore했다.
- 27은 별도 schema 2 사용자 catalog와 소유권·원본 hash를 journal에 기록한 두 catalog
  선택 설정으로 분리한다. 외부 프로젝트의 override 방법은 참고 관찰이며 Apple 계약이
  아니다. 실제 파일 선택과 반복 잠금 재생을 확인하기 전 production gate를 열지 않는다.
- 첫 schema 2 재시도는 이전 다른 앱의 영상이 bundled catalog에 없어 사전 검증에서
  중단됐다. 공유 설정·Index 쓰기 전에 멈추고 준비 기록을 Restore했다. 이전 선택 UUID는
  별도의 인식된 schema 1 cache에서 확인할 수 있게 분리했으며 그 기록을 새 catalog에
  복사하지 않는다. 알 수 없는 UUID·잘못된 cache는 계속 차단한다.
- CodeRabbit이 확인한 maintenance의 누락 asset 재참조와, 사진/no-Linked 외부 선택 때문에
  Restore가 막히는 경로를 수정했다. Apply 구조 검증과 Restore 읽기 검증을 분리하고,
  외부 선택에 소유 choice가 없으면 Index bytes를 다시 쓰지 않는다. fixture로 재현했다.
- 새 photo/no-Linked 회귀 테스트의 첫 실패는 선택 내용이 아닌 binary plist 재직렬화 순서
  차이였다. 내용이 동일한 selective restore는 원본 current bytes를 유지하도록 고쳤다.

## 2026-11-13 macOS 27 Native Lock 후속 조사

- schema 1을 읽을 수 있다는 이유만으로 26 journal을 27에서 자동 인계하는 접근은
  사용하지 않는다. 생성 OS를 새 journal에 기록하고, 기존 userAerials의 누락 값은
  26으로 취급한다. upgrade Restore를 자동 적용과 분리하고 원본 전체 replay를 금지한다.
- Restore의 manifest backup hash 검증이 index 복원보다 늦었다. 두 rollback 입력의
  사전 검증을 journal/agent 변경 앞으로 옮겨 손상된 backup의 부분 복원을 방지한다.
- 공통 Aerial 안내 문구에서 26 전용 표기를 없앤 첫 테스트는 기존 문자열 기대값 때문에
  실패했다. 공통 문구의 영어·한국어 번역과 기대값을 함께 갱신했다. OS별 쓰기 정책과
  저장소 형식 검증은 계속 별도로 유지한다.
- 후보 빌드의 plist 검사에서 `MARKETING_VERSION` 들여쓰기 오류로 버전 키가 빠진 것을
  발견했다. XcodeGen base 설정으로 수정하고 생성 프로젝트와 실제 bundle의 0.5.1 (22)를
  다시 검사한다. 버전이 없는 후보는 설치하지 않았다.
- 27 후보의 fixture/build 성공은 실제 service lifecycle 증거가 아니다. 읽기 전용
  실기기 preflight와 원본 backup 검증까지만 수행했으며 승인 전 실기기 쓰기는 보류한다.

## 2026-11-11 macOS 27에서 기존 Aerial 경로 재사용 검토

- macOS 27.2.1에서 macOS 26과 같은 경로의 schema 1 manifest, 로컬 media·thumbnail,
  `Linked` 및 바이너리 option을 읽을 수 있었다. 같은 schema로 파일을 읽을 수 있는지는
  agent 재시작, mapping 유지, 반복 잠금, 재부팅 또는 선택적 복원의 안전성을 입증하지
  못한다. macOS 27의 backend를 활성화하지 않았다.
- 기존 Restore는 journal을 `restoring`으로 바꾸고 Index를 쓴 뒤 backend와 OS를
  검사했다. 호환성 검사를 journal 전환과 에이전트 정지 앞으로 옮겼다. 활성 기록의
  주기 유지보수와 시작·unlock 후 refresh에도 같은 정책을 적용했다.
- 기본 Command Line Tools 대신 전체 Xcode를 지정했다. 관리 sandbox 안에서는
  SwiftPM manifest 실행이 `sandbox_apply: Operation not permitted`로 실패했다.
  전체 Xcode를 명시한 sandbox 밖 실행으로 fixture를 검증했다.
- 첫 롤백 fixture는 메모리의 생성 직후 기록과 디스크에서 재로드한 기록을 비교해
  실패했다. ISO 8601 날짜 인코딩에서 소수 초가 정규화되므로 저장 직후 읽은 기록을
  기준으로 비교하도록 테스트를 수정했다.

- 첫 Xcode 27 CI에서 앱과 helper 빌드는 성공했으나 `lipo -verify_arch` 호출이
  runner에서 입력 인자를 거부했다. Xcode에서 선택한 `xcrun lipo -archs` 결과로
  ARM64·x86_64를 검증하고 `vtool`로 각 배포 대상을 검사한다.
  [첫 Xcode 27 실행](https://github.com/hodadako/hikari/actions/runs/42925232112/job/130209978606)

## 2026-10-30 v0.4.0 알림 테스트의 버전 표기 기대값

- 새 업데이트 알림 테스트는 GitHub tag `v0.4.0`이 알림 본문에 그대로 표시된다고 기대해 실패했다. Hikari의 `HikariVersion`은 의미상 같은 trailing `.0`을 정규화하므로 기존 `LatestRelease.displayVersion`은 `v0.4`를 반환한다.
- 앱의 기존 버전 표기 동작은 바꾸지 않는다. 테스트를 고정 tag 문자열 대신 `release.displayVersion`과 비교하도록 수정했다. 수정 뒤 전체 Xcode 테스트 suite가 통과했다.

## 2026-10-30 v0.4.0 병합 및 태그 시점

- Swift CodeQL 검사가 진행 중일 때 PR #70 일반 merge가 base branch policy에 의해 거절됐다. 저장소에서 auto-merge도 허용하지 않아 `--auto` 사용 역시 불가능했다.
- 검사를 우회하지 않고 PR CI·CodeQL이 모두 통과할 때까지 기다린 뒤 일반 merge했다. main의 네 runner CI와 Actions·Swift CodeQL도 통과한 merge commit에만 `v0.4.0` 태그를 만들었다.
- 태그 명령이 로컬에서 `bad object type`으로 실패한 이유는 새 main merge commit을 clone이 아직 가져오지 않은 상태였기 때문이다. `git fetch origin main:refs/remotes/origin/main`으로 원격 main을 갱신하고 검증된 `df6a643f`에 태그를 만들었다.

## 2026-10-30 문서 병합 뒤 macOS 26 Intel XCTest worker 종료

- v0.4.0 release 검증 문서 PR을 main에 병합한 뒤 macOS 26 Intel CI의 `WallpaperControllerTests.testCloseCancelsPendingRecovery`가 실패했다. 로그에는 테스트 시작 뒤 XCTest worker가 비정상 종료되어 test session이 다시 시작됐다고 기록됐지만 assertion 실패나 제품 오류는 나오지 않았다.
- 실패한 macOS 26 Intel job만 재실행하자 전체 unit test가 통과했고 CI Gate도 성공했다. 나머지 세 runner도 첫 실행에서 통과했다.
- 재현되지 않은 worker 종료에 대해 제품 코드나 테스트 동작은 바꾸지 않는다. 같은 테스트가 반복해서 실패하면 xcresult와 crash/timeout 진단을 먼저 확보하고 원인을 분리한다.

## 2026-10-22 README PR #61의 CodeQL 병합 차단

- PR #61의 문서 전용 변경에서는 CodeQL workflow가 Actions 분석만 선택했고, `protect main` ruleset의 CodeQL code-scanning 조건을 만족하지 못해 merge state가 `BLOCKED`였다. 일반 merge는 base branch policy로 거절됐고, auto-merge 시도는 저장소에서 auto-merge가 꺼져 있어 거절됐다. admin 우회는 사용하지 않았다.
- docs-only 최적화로 생략된 Swift 분석을 같은 PR 브랜치에서 `workflow_dispatch`로 실행했다. Actions와 Swift 분석이 모두 성공한 뒤 PR 상태가 `CLEAN`으로 바뀌었고, PR은 merge commit `b091097`로 병합됐다.
- main push의 CI matrix는 기존에 macOS 15 ARM64/Intel만 포함했지만 `CHANGE_GUARDRAILS.md`는 main push와 정상 tag에 macOS 15/26 ARM64/Intel 전체 검증을 요구한다. 확인된 차이를 해소하기 위해 main push matrix를 네 runner로 확장했다. Pull request의 대표 macOS 15 runner와 정상 tag의 네 runner는 그대로 유지한다.

## 2026-10-22 main CI macOS 26 Intel의 초기 영상 준비 timeout

- release prep commit `c281e17`의 main CI에서 macOS 26 Intel의 `WallpaperControllerTests.testCloseCancelsPendingRecovery`가 실패했다. 실패는 복구 동작 assertion이 아니라 테스트용 영상을 만든 뒤 첫 표시 프레임과 재생 상태를 기다리는 `preparePlayback()`의 5초 timeout에서 발생했다. macOS 15/26 ARM64와 macOS 15 Intel은 통과했다.
- `preparePlayback()`의 테스트 전용 대기를 15초로 늘리고, 만료 시 ready window 수, playback 상태, AVPlayer item 상태와 오류를 출력한다. 제품 복구 grace period나 재생 동작은 변경하지 않았다. PR #65의 CI와 CodeQL이 통과했고, 수정은 `9715c3d`로 병합됐다.
- 병합 main CI `39652173654`의 macOS 15/26 ARM64·Intel 네 runner와 CodeQL `39652173652`의 Actions·Swift 분석이 모두 통과했다. v0.3.9 tag CI `39654717415`도 네 runner의 테스트·coverage·패키징과 CI Gate를 통과해 GitHub Release가 게시됐다.

## 2026-10-21 v0.3.7 태그 CI macOS 26 Intel의 AVPlayer 준비 대기 실패

- v0.3.7 태그 CI `39606112794`에서 `VideoRendererTests.testMissingQueueItemRequiresRecoveryAndReloadsSelectedContent`가 `waitForItem`의 5초 제한 시간에 걸렸다. 실패 시 item 상태와 AVFoundation 오류가 출력되지 않아 원인을 구분하기 어려웠다. 같은 테스트는 main macOS 15 Intel 첫 시도에서도 실패한 뒤 재실행에서 통과했다.
- AVPlayer item의 준비는 비동기이므로 테스트 helper의 5초 대기는 Intel runner에서 안정적이지 않았다. PR #64에서 대기를 15초로 늘리고, item이 `.failed`가 되면 오류를 즉시 표시하며 timeout 시 현재 상태와 오류를 포함하도록 보완했다. 제품의 5초 recovery grace는 변경하지 않았다.
- PR #64의 macOS 15 CI와 CodeQL Actions·Swift 분석이 통과했다. v0.3.7 태그는 이동·재사용하지 않으며 태그 CI 실패로 GitHub Release는 생성되지 않았다. 후속 릴리스는 v0.3.8 (18) 새 태그로 검증한다.
- v0.3.8 태그 CI는 macOS 15/26 ARM64/Intel 네 runner에서 통과했고 GitHub Release가 게시됐다. 설치와 checksum 검증 결과는 `docs/VERSION_ISSUES.md`에 기록했다.

## 2026-10-21 v0.3.6 태그 CI의 macOS 26 wake 복구 테스트 실패

- 제한 시간을 15초로 늘린 뒤 `macos-15` CI는 통과했지만, v0.3.6 태그 CI의
  `macos-26` ARM64와 `macos-26-intel` runner에서
  `testWakeRecoveryRepopulatesEmptyQueueOnSamePlayerAndWindows`가 각각 1.967초와 2.846초
  만에 `XCTAssertNotNil(player.currentItem)`에서 실패했다. 시간 제한 초과가 아니었다.
- 원인은 `waitForPlayback`이 controller의 재생 플래그와 ready window 수만 확인한 것이다.
  기존 값이 남아 있으면 새 queue item을 기다리지 않고 반환할 수 있었다.
- 해당 테스트가 player를 helper에 전달하고 `currentItem` 존재도 함께 기다리도록 수정한다.
  제품의 5초 recovery grace는 그대로 유지한다. 이 수정 후 `macos-26` tag CI 결과를
  다시 확인한다.
- 이미 push한 v0.3.6 tag는 이동하거나 재사용하지 않는다. 태그 CI가 실패해 GitHub Release는
  게시되지 않으며, 후속 수정은 v0.3.7 (17) 새 tag로 검증한다.

## 2026-10-21 main CI macOS 15 Intel의 AVPlayer 준비 시간 초과

- PR #63 병합 커밋의 첫 main CI 시도에서 `VideoRendererTests.testMissingQueueItemRequiresRecoveryAndReloadsSelectedContent`가 실패했다. 테스트 helper가 만든 영상의 `AVPlayerItem`이 5초 안에 `.readyToPlay`가 되지 않아 `waitForItem` 제한 시간에서 종료됐다.
- 같은 커밋의 실패 작업을 재실행한 결과 macOS 15 ARM64와 Intel 테스트 및 CI Gate가 통과했다. 제품 코드와 테스트 코드는 수정하지 않았으므로 이 결과만으로 제품 회귀를 단정하지 않는다.
- 동일 실패가 다시 발생하면 제한 시간을 무작정 늘리기 전에 `currentItem` 유무·상태·오류와 생성 영상의 재생 가능성을 확인한다.

## 2026-10-20 main CI의 wake queue 복구 테스트 timeout

- PR 검사에서는 통과한 `WallpaperControllerTests.testWakeRecoveryRepopulatesEmptyQueueOnSamePlayerAndWindows`가 main push CI의 macOS 15 ARM64와 Intel에서 실패했다. Actions run `39441509851`과 `39445579260` 모두 `Recovered queue did not display video and resume playback`을 보고했다.
- 로그에는 테스트 deadline 직전에 `Rebuilding selected video's playback queue`가 기록됐다. 제품은 일시적인 빈 queue를 5초간 허용하고, 그 뒤 AVPlayer item과 표시 surface가 준비될 시간이 추가로 필요하다. 기존 테스트 timeout 5초는 이 두 구간을 모두 포함하기에 짧았다.
- 제품 복구 grace period는 줄이거나 제거하지 않는다. wake 통합 테스트의 playback 대기만 15초로 늘려 queue 복구와 WindowServer 첫 프레임 준비를 모두 기다린다.
- 수정 후 macOS 15 PR CI와 main push CI 결과를 확인한다.

## 2026-10-20 업데이트 안내 구현의 Xcode 검증

- 초기 Xcode 테스트 컴파일에서 테스트 내부의 `makeMonitor()` 지역 함수가 main actor
  문맥을 상속하지 않아 `AppUpdateMonitor` 생성이 거부됐다. helper에 `@MainActor`를
  명시해 수정했다. 제품 코드의 actor 격리를 낮추지 않았다.
- sandbox 내부 Xcode 실행은 macOS 서비스와 테스트 완료 distributed notification
  접근도 거부했다. 시스템 developer directory를 변경하지 않고 `DEVELOPER_DIR`로
  설치된 전체 Xcode를 지정한 뒤, 승인된 sandbox 밖에서 빌드·테스트했다.

## 2026-10-20 PR #57 CI의 empty queue 복구 테스트 실패

- macOS 15 CI에서 `VideoRendererTests.testMissingQueueItemRequiresRecoveryAndReloadsSelectedContent`
  가 queue 제거 직후 복구를 기대해 실패했다. 구현은 일시적인 item 부재를 허용하며,
  최초 감지부터 5초가 지나야 복구를 요청한다.
- 즉시 복구 assertion을 최초 감지 시 `false`, 이후 최대 7초 동안 상태를 기다려
  `true`를 확인하는 방식으로 수정했다. reload 뒤 item 준비·음소거·Pause 검증은 유지한다.
- 정확한 5초 경계는 기존 `PlaybackItemHealthTests`가 주입한 시각으로 검증한다.
- 전체 Xcode toolchain의 `swift test --filter VideoRendererTests`로 3개 테스트가
  통과했다. sandbox 내 실행은 기존에 기록된 module-cache 쓰기 제한으로 실패해
  sandbox 밖에서 검증했다. macOS 15 GitHub CI 결과는 별도 확인 대상이다.

## 2026-10-09 장시간 잠자기 뒤 검은 데스크톱 복구 보완

### 원인과 해결

- 2026-10-01의 `WaitingForPlaybackItem` 로그에 대응해 template의 실패 알림뿐 아니라
  current item 부재·실패 및 looper 실패를 확인한다. 동일 URL이라도 고장난 queue는
  다시 준비하고 공유 player·음소거·사용자 Pause 의도를 유지한다.
- wake 알림은 기존 `scheduleRecovery`에서 일반 display topology 확인으로만 연결됐다.
  topology가 그대로이고 item은 건강한데 표시 surface만 손실된 경우에도 복구가 필요하다.
  실제 wake 요청을 display task와 별도로 보존하고 settled pass 뒤 기존 창 내부의
  replacement layer를 준비한다. 중간 display 알림이 task를 취소해도 wake 요청은 유지된다.
- 재생 중·일시정지 중 모두 5초 maintenance가 queue 상태를 검사한다. 일반 display
  연결·해제만으로 건강한 surface를 다시 만들지 않는 기존 정책은 유지한다.

### 실패한 검증 접근과 보완

- 초기 renderer 테스트가 존재하지 않는 `/tmp/ocean.mp4`를 사용하고 load/reload 직후
  item의 즉시 존재를 요구해 실패했다. 실제 H.264 영상을 테스트에서 생성하고
  AVFoundation의 비동기 준비 완료를 기다리도록 수정했다.
- wake 통합 테스트도 reload 직후의 item 존재 assertion만 실패했고 이후 실제 재생은
  복구됐다. 첫 프레임·재생 준비를 기다린 뒤 검사하도록 보완했다.
- 초기 준비 중 `.unknown` looper의 빈 queue를 고장으로 오인해 반복 reload하지 않도록
  5초 준비 유예를 적용한다. 계속 준비되지 않는 queue는 이후 maintenance에서 재시도한다.
- sandbox 내부 SwiftPM 실행은 사용자 module-cache 쓰기 권한으로 실패했다. 전체 Xcode를
  명시하고 승인된 sandbox 밖 실행에서 검증했다.

### 검증 범위

- `swift test --parallel` 84개 통과: 실제 영상 queue 제거 → 같은 URL reload,
  실패 media 감지, 초기 준비와 콘텐츠 해제 시 불필요한 복구 방지를 검사한다.
- Xcode의 실제 WindowServer/영상 테스트는 queue 제거 뒤 같은 player와 창으로
  첫 프레임·재생 복구, Pause 중 maintenance 복구와 Pause 유지, 기존 surface 회귀를 검사한다.
- 최종 Xcode 전체 94개 테스트가 실패·skip 없이 통과했다. wake 알림 두 종류 뒤
  display task가 재시작돼도 settled 후 wake callback은 한 번 발생하며, 일반 display
  변경만으로 wake surface rebuild가 발생하지 않는 것을 검사했다.
- wake와 display 알림을 NotificationCenter에 주입하는 테스트는 실제 하드웨어 잠자기
  또는 장시간 sleep 자체의 재현을 뜻하지 않는다. 원래 item이 사라진 macOS 내부 원인도
  기존 로그만으로 확정하지 않는다.
- 실제 장시간 잠자기와 다중 physical display 복귀, 설치본의 재발 여부는 별도 실사용
  검증이 필요하다. 이후 2026-10-09 수정본을 빌드·서명 검증 후 설치·실행했다.
  settings와 active marker는 실행 전후 hash가 같고 기존 transaction은 active다.
  Native Apply/Restore는 수행하지 않았다. 설치와 실제 장시간 sleep 검증을 혼동하지 않는다.

## 2026-10-01 데스크톱 검은 화면: 재생 item 없는 상태의 복구 누락

### 관찰과 원인 범위

- 설치본 0.3.5 (15), macOS 26.6.2, Hikari PID 771에서 바탕화면이 검게 보인다는
  사용자 보고를 조사했다. 원본 영상 파일은 존재하고 Native Lock transaction은 active,
  142개 Linked configuration은 모두 기존 asset ID를 유지했다.
- 12:57:29~33 KST wake/display 재구성 중 `invalid display identifier`,
  `CALocalDisplayUpdateBlock returned NO`, `SLSTransaction decode timed out`이 기록됐다.
- 12:57:40부터 13:03:28까지 재생 요청(rate 1)에도
  `AVPlayerWaitingWithNoItemToPlayReason` / `WaitingForPlaybackItem`이 반복됐다.
  13:04:26에야 paused로 전환됐으므로 현재 일시정지 설정만을 최초 원인으로 볼 수 없다.
  item이 없어진 내부 원인까지 이 로그로 확정하지는 않는다.
- 현재 소스는 같은 URL의 load를 생략하고 template item의 재생 실패 알림으로만
  `hasPlaybackError`를 설정한다. 주기 복구도 그 flag만 검사하므로 item 없는 대기 상태가
  자동 복구에서 빠진다. layer 교체만으로는 없는 playback item을 복구할 수 없다.

### 대응과 검증 한계

재생 queue/looper의 item 부재·실패를 감지하고 같은 영상을 다시 준비하는 복구가 필요하다.
이번 요청은 원인 조사로, 제품 코드·앱·사용자 설정·Native transaction은 변경하지 않았다.
원시 로그는 `/tmp/hikari-black-20261001/hikari.log`에 보관했다(임시 자료).
화면 확인을 위한 computer-use는 `Sky Computer Use native pipe startup failed`로 실패해
직접 화면 검증이나 재생 조작은 수행하지 못했다. 로그·파일 검사로 조사했으며, 화면이
복구됐다고 기록하지 않는다.

### 2026-10-05 후속 조사와 소스 수정

- `pmset -g log`에서 10월 1일 12:01:22부터 잠자기 상태였고, 중간의 maintenance
  DarkWake 뒤 12:57:29에 사용자 활동으로 FullWake한 것을 확인했다. 위 재생 item 부재와
  display 오류가 시작된 시각과 일치하므로 장시간 잠자기 복귀가 유력한 재현 조건이다.
  item이 사라진 AVFoundation 내부 원인까지 확정한 것은 아니다.
- `VideoRenderer`가 current URL과 looper를 유지하지만 queue item이 5초 이상 없는
  경우, 또는 현재 item이 failed 상태인 경우 같은 영상을 다시 준비하도록 했다. 잠깐의
  queue 교체는 복구를 시작하지 않고, item이 돌아오면 유예 시간을 초기화한다. 기존
  `failedToPlayToEndTime` 복구도 유지한다.
- item 부재·복귀·실패 상태의 단위 테스트 3개와 Hikari Xcode 전체 테스트가 통과했다.
  실제 장시간 잠자기 뒤 화면 복구는 아직 재현 검증하지 않았으며, 설치본 0.3.5에는
  이 소스 수정이 포함되지 않았다. Native Lock transaction과 사용자 설정은 건드리지 않았다.

## 기본 Command Line Tools SDK로 Native Local 설치 빌드

### 관찰

2026-09-19 `scripts/build-hikari.sh`를 기본 developer 경로에서 실행하자
`unable to load standard library for target 'arm64-apple-macosx15.0'`로
`swiftc` 단계가 중단됐다. 소스 오류가 아니라 현재 Mac의 `xcode-select`가
`/Library/Developer/CommandLineTools`를 가리키고, 전체 Xcode toolchain과 SDK가
선택되지 않은 상태였다. 설치 대상 `/Applications/Hikari.app`은 이 실패에서
교체되지 않았다.

### 해결

전체 Xcode 26.6 toolchain의 `swiftc`와 macOS 26.5 SDK를 `PATH`·`SDKROOT`로
명시해 같은 스크립트를 다시 실행했다. ad-hoc 서명, strict verification, 설치가
통과했고, 다른 Mac 빌드 절차에서도 전체 Xcode를 선택하라는 기존 문서 지침을
유지한다.

## Space 복구에서 두 번째 `NSWindow`를 만들어 ready surface를 교체

### 관찰

v0.3.4의 검은 프레임 방지 수정은 기존 창 뒤에 같은 크기의 replacement
`NSWindow`를 만들고 영상 프레임이 준비되면 위로 올렸다. 검은 프레임은 사라졌지만,
사용자 확인에서 Space 전환 중 화면이 약간 커졌다 작아지는 현상이 남았다. Space
애니메이션 중 WindowServer가 같은 display geometry의 desktop window 두 개를 잠시
합성하는 경로는 불필요한 창 geometry 재평가를 만들 수 있다.

### 해결

`NSWindow`는 display마다 하나만 유지한다. 복구용 `AVPlayerLayer`만 현재
`WallpaperPlayerView` 안에서 뒤에 준비하고, `isReadyForDisplay`가 true가 된 뒤
Core Animation transaction 안에서 기존 layer와 교체한다. Space 초기 pass에서는
`NSScreen` geometry를 다시 읽어 `setFrame`하지 않고 all-Spaces membership와
ordering만 재확인한다. 물리 디스플레이 geometry는 display-parameter recovery에서만
동기화한다.

새 layer가 준비되지 않으면 기존 layer와 창을 그대로 보존하고 3초 뒤 replacement만
버린다. 공유 `AVPlayer`와 현재 item, 재생 위치·rate·음소거 상태는 변경하지 않는다.

## Pause 직후 raw CMTime의 완전 동일성을 요구한 테스트

v0.3.3 tag CI `34537513600`의 macOS 15 Intel에서 `AVPlayer.pause()` 직후 측정한
765325ns가 surface 교체 뒤 921361ns가 되어 equality 테스트가 실패했다. 약 0.156ms의
clock settling은 30fps 영상 한 프레임보다 작고, 이것만으로 seek나 재생 재개를 뜻하지
않는다. v0.3.4에서는 한 프레임 이내의 시간 보존과 rate 0을 검사하고,
`AVPlayerItem.timeJumpedNotification`에 inverted expectation을 걸어 실제 seek도
별도로 배제한다. 실패한 태그는 재사용하지 않고 후속 버전을 올린다.

## Space 복구에서 기존 창을 먼저 닫고 공유 player를 seek

### 관찰과 원인

2026-09-09~10 조사에서 독립 Space 전환의 80/220/400ms 순차 확인 뒤
`rebuildWindowsIfContentAvailable`이 모든 기존 `AVPlayerLayer`를 분리하고 검은 배경의
새 창을 즉시 표시했다. 새 레이어의 첫 프레임 준비를 기다리지 않았으며, 같은 공유
player를 유지하면서도 seek를 실행했다. 동일한 밝은 H.264 테스트 영상의 복구 20회를
60fps ScreenCaptureKit으로 비교했을 때 수정 전에는 498개 complete sample 중 화면
중앙 영역이 검은 sample 1개, 수정 후에는 496개 중 0개였다.

### 해결

기존 window/surface를 유지한 채 같은 player의 replacement를 그 뒤에 준비한다.
`AVPlayerLayer.isReadyForDisplay`가 true인 display만 새 창을 위로 올린 뒤 기존 창을
닫는다. player item·clock을 유지하므로 surface 교체를 위한 seek·play·pause는 하지
않는다. Space settled 복구 자체와 display-derived 알림의 surface 보존 정책은 유지한다.
중복 요청은 준비 중인 replacement를 재사용하고, 3초 안에 준비되지 않으면 기존 창을
보존하면서 replacement만 정리한다. 콘텐츠 교체·종료·display 제거/geometry 변경도
pending replacement를 정리한다.

### 실제 전환 자동화의 한계

CGEvent와 System Events의 Control+방향키 입력은 권한 사전 검사가 true이고 명령이
성공해도 `activeSpaceDidChange`가 관측되지 않았다. AppKit run loop를 추가해도 같았다.
Mission Control의 AX button click 역시 성공 응답만으로 실제 Space 전환을 입증하지
못했다. `tell application "Mission Control" to activate`는 응답을 기다리며 멈춰 해당
진단 프로세스를 종료했다. `open -a 'Mission Control'`은 UI를 열 수 있지만, 이미 열린
상태에서 다시 실행하면 닫힐 수 있다. UI 상태와 실제 Space 알림을 함께 확인하며,
키 입력·AX 성공 응답을 전환 성공으로 기록하지 않는다. 위 20회 수치는 복구 함수를
직접 실행한 비교이고, 실제 데스크톱 왕복 20회 성공을 뜻하지 않는다.
이 환경의 zsh `log` 함수는 `log stream`을 `too many arguments`로 거절하므로,
unified log 수집은 `/usr/bin/log stream`의 절대 경로로 실행한다.

## 구형 실행본의 메모리 진단에서 메뉴 자동화 및 제한된 leaks 결과 사용

2026-09-05 설치된 Hikari 0.3.2 (12)의 상태 항목은 System Events에서 Hikari로
식별됐지만 AXPress·click 및 관측된 위치의 마우스 이벤트로 팝오버를 열지 못했다.
앱에 초점을 둔 Space 입력도 playbackPreference를 바꾸지 않았다. 도구가 성공을
반환했다는 이유만으로 일시정지됐다고 간주하지 않는다. 사용자가 요청한 비교에서는
앱을 정상 종료한 뒤 playbackPreference만 임시로 paused로 바꿔 재실행하고,
측정 후 playing 및 원본 settings bytes를 복구했다. 이 결과는 동일 프로세스에서
Pause 직후 반환되는 메모리를 측정한 것이 아니다.

같은 진단의 leaks는 non-debuggable process 접근 제한을 경고했고, 재시작한
프로세스에서 14,000 bytes만 보고했다. 이것으로 재시작 전 약 240MiB의 추가 보유를
설명하거나 누수가 없다고 확정하지 않는다. vmmap의 allocated bytes와 재시작 전후
footprint를 비교하고, 정확한 원인은 debuggable 빌드의 장시간 allocation 추적으로
분리한다. 상세 조건과 측정값은 RESOURCE_USAGE_AUDIT_2026-09-05.md에 기록했다.

## 제품명 migration을 저장소 전체 문자열 금지로 검증

### 관찰

2026-08-31 CI의 `Reject retired product naming` 단계가 tracked content와 path 전체에서
`Lumina` 문자열을 금지했다. PR #49는 일반 앱 코드를 변경하지 않았지만, 과거 SwiftPM
module-cache 실패 기록의 `/Users/hodako/personal/lumina` 경로 때문에 metadata job이
즉시 실패했다.

### 원인과 해결

Hikari migration은 legacy archive, canonical `Lumina` storage path, bundle ID와 과거
진단 기록의 호환성 식별자를 의도적으로 보존한다. 따라서 일반 문자열/경로 전수 검사는
제품 표기 회귀와 호환성 데이터를 구별할 수 없다. 해당 CI 단계를 제거하고, Hikari
bundle name·display name·executable·release asset·tag/version처럼 실제 배포 표면을
검사하는 기존 gates를 유지한다.

## GitHub 자동 생성 CodeQL workflow를 Actions API로 비활성화

### 시도와 결과

저장소 YAML의 CodeQL workflow와 이름이 같은 과거 default-setup workflow
`dynamic/github-code-scanning/codeql`을 `gh workflow disable`로 정리하려 했다. GitHub는
동적 workflow의 disable 요청을 `HTTP 422: Unable to disable this workflow`로 거부했다.

### 해결

Code scanning default setup 상태를 API로 별도 확인한다. 현재 상태는 `not-configured`이고
동적 workflow는 2026-08-24 이후 실행되지 않았으므로 runner 비용이나 중복 분석은 없다.
저장소의 `.github/workflows/codeql.yml`만 현재 분석을 수행한다. 동적 항목이 다시 실행되는
경우에만 GitHub Code Security 설정에서 default setup을 해제하며, Actions workflow disable
API를 반복 호출하지 않는다.

## 문서 전용 PR에서 전체 Swift CodeQL 실행

### 관찰

README 두 파일만 바꾼 PR #42에서도 CodeQL workflow가 `actions`와 `swift` matrix를 모두
실행했다. Swift 분석은 Hikari를 새로 빌드하며 14분 44초가 걸렸고, CI workflow는 기존
`paths-ignore`에 따라 실행되지 않았다.

### 실패한 해결

처음에는 CodeQL의 `push`와 `pull_request`에 `docs/**`와 `**/*.md` 제외 조건을 추가했다.
그러나 `main` ruleset은 모든 PR commit에 CodeQL code-scanning 결과를 요구한다. README만
바꾼 PR #46에서는 workflow 자체가 생성되지 않아 code-scanning 결과도 없었고, PR은
`BLOCKED` 상태가 됐다. 관리자 bypass에 의존하는 이 방식은 일반 기여자 workflow로 사용할
수 없다.

### 수정된 해결

CodeQL workflow는 문서 전용 변경에도 시작하되, 먼저 Ubuntu job에서 base와 head의 변경
경로를 읽어 analysis matrix를 만든다. `docs/**`와 `**/*.md`만 바뀌면 빠른 `actions` 분석만
실행해 ruleset에 CodeQL 결과를 제공하고, `macos-15-intel` Swift build·분석은 matrix에서
제외한다. 소스나 workflow가 함께 바뀌거나 schedule·수동 실행이면 기존 actions+Swift 전체
분석을 유지한다. 같은 PR에 새 commit이 올라오면 이전 CI·CodeQL 실행을 취소하되 `main`과
release tag 실행은 취소하지 않는다.

## GitHub 저장소 이름 변경 뒤 이전 Codecov slug 유지

### 관찰

GitHub의 canonical 저장소가 `hodadako/hikari`로 바뀐 뒤에도 workflow와 README가
`hodadako/hikari` Codecov slug를 사용했다. 이전 slug의 badge는 `unknown`을 반환했지만
새 canonical slug의 badge는 실제 project coverage를 반환했다.

### 해결

Codecov upload slug와 README badge를 `hodadako/hikari`로 맞춘다. 앱 업데이트 API,
About 링크, release·security·clone 문서도 canonical GitHub URL을 사용한다. bundle ID,
저장 경로, 내부 module처럼 기존 설치·데이터 호환성을 위해 유지하는 `Hikari` 식별자는
변경하지 않는다.
## 활성 Hikari agent 앱을 Spotlight 이름으로 재실행

### 관찰

2026-09-01 활성 Native Lock transaction의 stale `WallpaperVideoExtension`을
안전한 앱 시작 refresh로 교체하려고, Hikari를 종료한 뒤 `open -a Hikari`를 실행했다.
LaunchServices가 `_LSOpenURLsWithCompletionHandler ... error -600`을 반환해 앱이 다시
시작되지 않았다. transaction journal과 wallpaper mapping은 변경되지 않았지만, 활성
transaction을 유지보수하는 앱이 불필요하게 중단된 상태가 됐다.

### 해결

agent 앱 재실행에는 Spotlight 등록 이름에 의존하지 말고 번들의 확인된 절대 경로를
사용한다: `open /Applications/Hikari.app`. 이 경로로 재실행한 뒤 Hikari PID와
`WallpaperAgent` 및 `WallpaperAerialsExtension` PID가 모두 새로 생긴 것을 확인한다.
Native Lock transaction ID가 그대로인지도 읽기 전용으로 확인한다.

## 실행 뒤 Hikari bundle에 strict code-signature 검증을 다시 수행

### 관찰

2026-09-01 `scripts/build-hikari.sh`의 pre-install ad-hoc signature verification은
통과했다. 그러나 Hikari를 처음 실행한 뒤 동일한 `/Applications/Hikari.app`에
`codesign --verify --deep --strict`를 실행하면 `com.apple.FinderInfo`와 Finder의
`Icon\r` resource fork 때문에 검증이 실패했다. 앱이 runtime custom/default Finder icon을
갱신하는 동작이 bundle metadata를 만들기 때문이다.

### 해결

배포 bundle의 strict signature는 Hikari를 열기 전에 검증한다. 실행 뒤 Finder icon
metadata를 기계적으로 지우면 사용자가 고른 icon override를 잃을 수 있으므로, Native Lock
복구나 lock-screen renderer 진단 과정에서 그 xattr을 제거하지 않는다.

## 다른 저장소 경로를 참조하는 SwiftPM module cache로 테스트 실행

### 관찰

2026-09-01 `hikari` 경로에서 `swift test --parallel`을 처음 실행했을 때
`.build` 안의 `SwiftShims` precompiled module이 이전
`/Users/hodako/personal/lumina` 경로에서 만들어졌다는 오류로 컴파일이 중단됐다.
제품 소스 컴파일 오류나 테스트 실패가 아니었다.

### 해결

`swift package clean`으로 재생성 가능한 SwiftPM build/module cache만 정리한 뒤
같은 명령을 다시 실행한다. 이 작업은 Native Lock transaction, 사용자 라이브러리,
wallpaper store를 건드리지 않는다. 이후 72개 테스트가 통과했다.

## 미추적 workflow 파일이 있는 작업 트리에서 PR 기준 브랜치 전환

### 관찰

2026-09-01 초기 화면 개선 변경을 최신 `main` 기준 PR로 분리하기 위해 staged
변경을 stash한 후 `git switch -c ... origin/main`을 실행했다. 기존 작업 트리의
미추적 `.github/labeler.yml`, `.github/release.yml`,
`.github/workflows/pr-automation.yml`이 `main`의 추적 파일을 덮어쓸 수 있어 Git이
전환을 거절했다.

### 해결

미추적 파일을 이동·삭제하지 않는다. 별도 Git worktree를 최신 `main`에서 만들고
stash한 변경을 그 worktree에만 적용해 PR을 생성한다. 원래 작업 트리의 사용자
파일과 브랜치는 그대로 보존한다.

## macOS 15 ARM CodeQL runner에서 Rosetta Homebrew 실행

### 관찰

포크 PR에서도 실행되도록 추가한 Advanced CodeQL Swift job의 첫 실행에서
`brew install xcodegen`이 `Cannot install under Rosetta 2 in ARM default prefix
(/opt/homebrew)!`로 실패했다. CodeQL이 설정한 실행 셸은 x86_64/Rosetta였지만 runner의
Homebrew 설치 위치는 ARM64였다.

### 해결

Swift CodeQL은 `macos-15-intel` runner에서 실행한다. 이 저장소의 release matrix에도 있는
native Intel 환경이므로 Homebrew, XcodeGen 및 CodeQL Swift tracer의 architecture가 일치한다.
XcodeGen 설치와 프로젝트 생성은 CodeQL 초기화 전에 수행하고, 초기화 뒤에는
`ARCHS=x86_64`의 실제 `xcodebuild`만 추적한다.

처음에는 이 전체 작업을 CodeQL 초기화 뒤에 실행했으나, Swift tracer가 ARM `xcodegen`에도
주입돼 `Trace/BPT trap`으로 종료했다. 따라서 XcodeGen 설치와 프로젝트 생성은 CodeQL 초기화
**전**에 수행하고, 초기화 뒤에는 실제 `xcodebuild`만 실행해 CodeQL의 build 추적 환경을
상속한다.

`xcodebuild`까지 ARM64로 실행한 두 번째 시도는 앱 빌드는 성공했지만 CodeQL이 Swift source를
하나도 처리하지 못했다. CodeQL이 제공한 `CODEQL_PLATFORM=osx64` tracer와 대상 build의
architecture가 달랐기 때문이다. ARM runner에서 Rosetta x86_64 build를 실행한 후속 시도도
수 분 동안 build 단계가 진행되지 않아 취소했다. 교차 architecture 경로 대신 native Intel
runner를 사용한다.

## Native Local CI 테스트 helper에서 명시적 `return` 누락

### 관찰

2026-08-22 Native Local CI runs `32564671678`와 최신 `32587430131`에서 macOS 15·26 두
runner의 Debug build는 통과했지만 Unit test 컴파일이
`missing return in instance method expected to return 'Data'`로 실패했다. 실패 지점은
`NativeLockModernTransactionTests.makeIndex(includeLinkedChoices:)`였다.

### 원인

`makeIndex`에 지역 변수와 조건문을 추가한 뒤 마지막
`PropertyListSerialization.data(...)` expression을 단일 expression 함수처럼 남겼다.
Swift는 앞에 실행문이 있는 함수에서 해당 expression을 암시적으로 반환하지 않는다.

### 해결

마지막 plist 생성식에 명시적인 `return`을 추가했다. 이 수정은 테스트 helper만 변경하며
Native Lock production code나 ad-hoc signing 구조를 변경하지 않는다. 수정 후에는 macOS
15·26 Native Local build/test와 Hikari release package gate를 다시 통과시켜야 한다.

## macOS 26 Lock Screen에서 portrait 영상이 세로로 늘어짐

### 관찰

2026-08-23 Hikari 선택 영상의 source와 Aerial용 output을 읽기 전용으로 검사한 결과 둘 다
1080×1920, identity preferred transform이었다. H.264 source를 10-bit HEVC Main10으로
변환한 뒤에도 Lock Screen 화면에서는 세로 방향으로 과도하게 늘어져 보였다. 따라서 이번
현상은 영상 pixel dimension이나 rotation metadata만의 문제로 단정할 수 없었다.

### 실패한 접근

`Linked` choice의 `Content.EncodedOptionValues`를 문자열 `$null`로 둔 채 코덱과 WallpaperAgent
재시작만 반복했다. 파일은 정상적으로 저장되고 mapping도 `active`가 됐지만 Aerial renderer가
배치 옵션을 자체 fallback으로 해석할 여지가 남아 있었다.

### 해결

- 기존 `Linked` choice에서 바이너리 `EncodedOptionValues`를 찾아 그대로 재사용한다.
- 값이 없는 새 choice에는 바이너리 plist
  `values → placement → picker → _0 → id = FillScreen`을 기록한다.
- 이 옵션을 macOS 26 Linked mapping에만 갱신하고, macOS 15 전체 choice 경로의 기존 동작은
  건드리지 않는다.
- `NativeLockModernTransactionTests`는 적용 후 option이 Data이고 선택 ID가 `FillScreen`인지
  확인한다.

최신 설치본의 실제 `Index.plist`에서 해당 Data를 decode해 `FillScreen`을 확인했고 transaction은
`4F264DEE-DEA1-427F-BBBB-3B033D1F2918`로 `active` 상태다. 최종 Lock Screen의 aspect-fit/crop
품질은 사용자가 잠금·해제해 수동 확인해야 하며, 여전히 늘어지면 renderer가 지원하는 다른
placement 값이나 letterbox 전용 사전 렌더링을 별도로 검증한다.

## `FillScreen` placement만으로 portrait Lock Screen 왜곡을 해결하려 한 접근

### 결과

사용자 확인 결과 바이너리 `FillScreen` option을 넣어도 세로 영상이 정상 비율로 보이지 않았다.
즉 `EncodedOptionValues` 타입은 필요한 조건이지만, macOS 26 Aerial renderer가 세로 원본
movie 자체를 Apple Aerial의 가로 canvas처럼 확장하는 문제까지 해결하지 못했다.

### 해결

Apple user Aerial store에 실제로 존재하는 로컬 영상은 3840×2160 또는 유사한 가로 비율이었다.
Hikari의 준비 단계가 1080×1920 원본을 그대로 저장하지 않도록, 1920×1080 16:9 canvas를
만들고 AVAsset video composition에서 source transform을 적용한 뒤 aspect-fit으로 중앙 합성한다.
이때 빈 영역은 검은색으로 두고 non-uniform scale이나 crop을 하지 않는다. 합성 결과를 다시
video-only 10-bit HEVC Main10으로 기록해 기존 Aerial codec 요구 조건도 유지한다.

새 방식은 source metadata만 확인하는 이전 검증과 달리 실제 Aerial 입력 프레임의 canvas
geometry를 바꾼다. 따라서 재적용 후 Lock Screen에서 portrait 내용이 늘어나지 않는지 수동
확인한다.

## 원본 `AVAssetTrack`을 직접 합성해 portrait 위치가 왼쪽으로 밀린 접근

### 관찰

16:9 canvas에 aspect-fit을 적용한 첫 구현은 비율과 letterbox는 보존했지만, 실제 생성된
`1280×720` preview의 비검정 영역이 `x=242…663`으로 측정돼 canvas 중심보다 왼쪽에 있었다.
`fitTransform`의 수학적 bounds는 중앙을 가리켰으므로, 단순히 translation에 상수를 더하는
방식은 회전·가로 영상에서 다시 틀어질 수 있다.

### 원인과 해결

`AVAssetReaderVideoCompositionOutput`에 원본 `AVAssetTrack`을 직접 전달할 때 compositor가
track의 source-space origin을 layer transform 평가에 다시 반영했다. 원본을
`AVMutableComposition`의 video track으로 먼저 삽입하고 그 track의 preferred transform을
identity로 설정한 뒤, 원본 transform·aspect-fit·center translation을 Hikari의 단일
layer transform으로 적용하도록 바꿨다. 이 경로는 magic pixel offset이나 crop을 사용하지
않는다.

### 검증

수정 후 transaction `61F4266D-F52F-42D4-8404-F5B69098A742`의 preview와 user Aerial
thumbnail 모두 `x=434…844`(중심 `639`)로 측정됐고, `1920×1080` 10-bit HEVC media와
active mapping이 30초 동안 유지됐다.

## macOS 26에서 `Linked` choice가 없는 Aerial catalog에 Native Lock Apply

### 관찰

2026-08-22 macOS 26.6.1의 Hikari `0.1.7 (8)`에서 user Aerial manifest에
Hikari asset/category를 transaction으로 추가하는 단계는 성공했지만, user
`Index.plist`에는 `Desktop`과 `Idle` choice만 있고 `Linked` container가 하나도
없었다. Apply는 `No wallpaper choices were found to update.`로
`recoveryRequired`가 됐으며 active marker는 만들어지지 않았다.

### 원인

macOS 26 user backend는 Lock Screen 전용 `Linked` choice만 Hikari asset으로
바꾸도록 설계돼 있다. 이 Mac의 현재 wallpaper topology는 해당 choice를
materialize하지 않았고, `Desktop` 또는 `Idle`을 대체하면 Lock Screen 전용 적용이라는
범위와 사용자의 기존 wallpaper/screen-saver 설정 보존 규칙을 위반한다.

이는 macOS 26 전체가 Native Lock을 지원하지 않는다는 뜻은 아니다. 2026-08-16의
다른 Mac active transaction에서는 Hikari asset을 가리키는 모든 `Linked` choice가
실제로 유지됐으며, 이후 검은 화면은 mapping 실패가 아니라 renderer refresh 누락으로
분리해 수정했다. 따라서 이 실패는 현재 Mac의 index topology 차이로 한정한다.

### 해결

- `Desktop`과 `Idle`을 fallback 값으로 재사용하는 방식은 시도하지 않는다.
- 성공 Mac에서 새 앱이 실행 직후 만든 결과를 읽기 전용으로 관찰했다. 기존 manifest의
  실제 Apple Aerial asset을 선택하고, `Index.plist`를 `SystemDefault`·현재 Space·display
  아래의 `Type: linked`/`Linked` 구조로 materialize했으며, manifest에 새 Hikari record는
  추가하지 않았다.
- Hikari는 이 관찰된 lifecycle을 transaction 안에서 재현한다. 원본 `Index.plist`를 먼저
  `prepare` 백업하고, manifest에 이미 존재하며 media/preview 파일이 실제로 있는 Apple
  Aerial asset과 현재 `com.apple.spaces`·NSScreen 식별자를 사용해 Linked topology를 만든
  다음 Hikari asset/category와 Linked choice를 적용한다.
- Hikari Lock Screen의 **Restore Previous Wallpaper**는 materialization과 Hikari 적용을
  모두 원본 bytes로 되돌린다. manifest hash가 바뀐 경우에도 다른 Hikari asset이 shared
  category를 사용하면 해당 category는 보존한다.
- 성공 Mac은 Apple Aerial을 선택한 뒤 `SystemDefault`·display·Space 아래에 `Linked`
  choice가 materialize됐고, 현재 Mac은 당시 `Desktop`·`Idle`만 있었다. 이제 Hikari는
  선택 영상이 있는 첫 실행에서 이 초기화를 자동 수행한다.

## 화면 보호기에서 앱 샌드박스 경로를 강제 사용

### 시도

화면 보호기에서 비디오를 확실히 찾기 위해 `SharedContainer.screenSaverRootURL`을 강제로 지정하고 `playImmediately()`를 호출했다.

### 결과

v0.2.5 이후 실제 Hikari 잠금 화면의 비디오 재생이 회귀했다. 화면 보호기 프로세스의 컨테이너 구성과 맞지 않는 경로일 가능성이 높다.

### 해결

화면 보호기에서는 `SharedContainer()`의 기본 해석과 일반 `player.play()`를 사용한다. 이 복원은 v0.2.6에서 CI를 통과했다.

## 설치된 화면 보호기는 앱 업데이트로 자동 갱신된다는 가정

### 시도/가정

Hikari.app만 업데이트하면 `~/Library/Screen Savers/Hikari.saver`도 최신 코드가 된다고 보았다.

### 결과

앱에 내장된 saver와 별도 설치된 saver의 버전이 달라질 수 있었다. 실제로 설치 위치에는 v0.1.12가 남아 있었고, 앱은 더 최신 버전이었다.

### 해결

- 앱의 화면 보호기 업데이트 흐름을 실행해 별도 설치본을 갱신한다.
- 문제 재현 시 앱 번들만 보지 말고 `~/Library/Screen Savers/Hikari.saver`의 버전과 실제 실행 프로세스가 매핑한 바이너리를 함께 확인한다.

## 화면 보호기 파일 교체만으로 이미 실행 중인 프로세스가 바뀐다는 가정

### 시도/가정

`.saver`를 디스크에서 교체한 뒤 바로 다음 화면 보호기 실행이 새 바이너리를 사용할 것으로 보았다.

### 결과

장시간 실행 중인 `legacyScreenSaver` 프로세스가 삭제된 옛 바이너리를 계속 메모리에 매핑할 수 있었다.

### 해결

실행 중인 화면 보호기 프로세스를 종료한 뒤 다시 시작하여, 새 프로세스가 설치된 최신 `.saver`와 비디오를 매핑하는지 확인한다.

## 단축키에 Accessibility 권한만 요청

### 시도

전역 CGEvent tap의 동작 조건으로 Accessibility 권한만 확인했다.

### 결과

macOS 15에서는 키보드 이벤트 감시에 Input Monitoring 권한도 필요할 수 있어 event tap 생성이 실패하고 단축키가 동작하지 않았다.

### 해결

v0.2.8부터 Accessibility와 Input Monitoring을 함께 사전 확인·요청한다. 앱 업데이트로 서명이 달라지는 ad-hoc 배포에서는 TCC 권한이 다시 필요할 수 있다.

## Input Monitoring 사전 판정을 event tap 생성의 하드 게이트로 사용

### 시도

v0.2.8은 `CGPreflightListenEventAccess()`가 true일 때만 `CGEvent.tapCreate`를 호출했다.

### 결과

시스템 설정에서 Hikari의 Input Monitoring 토글이 켜져 있어도 사전 판정이 false이면
이벤트 탭을 만들 기회 자체가 없었다. Accessibility가 허용된 내장 키보드 환경에서도
단축키가 동작하지 않는 상태가 확인됐다.

### 해결

v0.2.9부터 사전 판정은 권한 안내용으로만 사용한다. Accessibility가 허용됐다면
CoreGraphics의 실제 `CGEvent.tapCreate`를 시도하고, 그 결과를 활성화 여부로 사용한다.

## 시스템 설정의 권한 행만 보고 현재 실행본 권한이 있다고 판단

### 관찰

ad-hoc 서명된 v0.2.10에서 시스템 설정에 Hikari 행이 보이더라도, 실행 중인
프로세스의 `AXIsProcessTrusted()`는 `1`이고 `CGPreflightListenEventAccess()`는
`0`인 상태가 실제로 확인됐다. 이 상태에서는 Hikari가 키보드 이벤트를 받을 수
없어 macOS 기본 잠금만 실행됐다.

### 해결 및 검증

두 TCC 권한을 재부여하고 Hikari를 재실행한 뒤, 현재 프로세스에서 두 API가 모두
`1`을 반환하는 것을 확인했다. 같은 프로세스는 `Global keyboard event tap enabled`
로그도 남겼다. 권한 문제를 판정할 때는 UI 색상만 보지 않고 이 런타임 상태와 탭
생성 로그를 함께 확인한다. ad-hoc 릴리스는 코드 정체성이 바뀔 수 있으므로,
장기적으로는 Developer ID 서명으로 배포 정체성을 고정해야 한다.

## 표준 macOS 잠금 단축키에 세션 단계 event tap만 사용

### 시도

`Control` + `Command` + `Q`를 `.cgSessionEventTap`에서 가로챘다.

### 결과

권한·설정·실행 버전이 정상인 내장 키보드 환경에서도 macOS가 표준 잠금 조합을
세션 탭 전에 소비할 수 있었다.

### 해결

v0.2.10부터 `.cghidEventTap`을 먼저 만들고, 해당 위치를 지원하지 않는 경우에만
세션 탭으로 폴백한다. 생성과 단축키 수신은 unified log로 확인 가능하게 남긴다.

## 권한이 정상인데 단축키가 동작하지 않는 경우 Karabiner를 단순 충돌로 판단

### 확인 결과

v0.2.8 실행본에서 다음 상태를 실제 시스템 설정으로 확인했다.

- `overrideSystemLockShortcut`이 `true`
- Hikari가 실행 중이며 앱과 설치된 `.saver`가 모두 v0.2.8
- Accessibility와 Input Monitoring의 Hikari 토글이 모두 켜짐
- Karabiner의 활성 프로파일에는 Q 키 또는 잠금 조합을 직접 가로채는 complex modification이 없음

### 실제 원인

해당 Karabiner 장치 설정은 물리 `left_command`를 `left_option`으로,
물리 `left_option`을 `left_command`로 바꾼다. Hikari는 `Control` +
`Command` + `Q`만 받고 Option 또는 Shift가 포함된 이벤트는 거부한다.
따라서 이 외장 키보드의 물리 `Control` + `left_command` + `Q`는
`Control` + `Option` + `Q`가 되어 단축키가 발동하지 않는다.

### 해결

- 이 외장 키보드에서는 물리 `Control` + `left_option` + `Q`를 사용한다.
- 내장 키보드 또는 Karabiner 변환이 적용되지 않는 장치에서는 원래의
  `Control` + `Command` + `Q`를 사용한다.
- 그래도 동작하지 않으면 `Shortcut Status`가 Active인지 확인하고, 실제
  키 입력 장치와 Karabiner EventViewer의 변환 결과를 함께 확인한다.

## 화면 보호기 프로세스가 남아 있는 상태에서 잠금 실행 결과를 단축키 실패로 판단

### 관찰

현재 설치본으로 갱신한 뒤에도 이전 `legacyScreenSaver` 프로세스가 예전
`.saver` inode를 계속 매핑하고, 새 프로세스가 동시에 실행될 수 있다.

### 영향

이 상태는 Hikari의 키 이벤트 탭을 막지는 않지만, 단축키가 호출하는
ScreenSaverEngine 실행 요청이 이미 실행 중인 화면 보호기 때문에 눈에 띄는
새 화면 전환 없이 성공으로 반환될 수 있다.

### 대응

문제 재현을 판별할 때는 키 입력 수신과 화면 보호기 시작을 분리한다. 실제
화면 보호기 프로세스가 중복·잔존했다면 종료 후 새 프로세스로 다시 확인한다.
후속 설치 갱신 흐름은 Hikari가 선택된 경우 이 호스트를 종료해 다음 실행이
새 번들을 사용하도록 한다.

## 자동 화면 보호기의 큰 영상 크기를 재생 버그로 판단

### 관찰

16:9 영상이 약 3:2 디스플레이에서 크게 잘려 보였다.

### 원인

`Fill` 모드는 의도적으로 `.resizeAspectFill`을 사용하므로 화면을 채우기 위해 영상 일부가 잘린다.

### 해결

전체 영상 표시가 필요하면 설정의 크기 조절 모드를 `Fit`으로 선택한다. `Fill` 동작 자체는 변경하지 않는다.

## Command Line Tools만 설치된 환경에서 XCTest 실행

### 시도

전체 Xcode 없이 `/Library/Developer/CommandLineTools`의 SwiftPM으로 `swift test`를
실행했다.

### 결과

해당 설치에는 `Testing.framework`만 있고 `XCTest` 모듈이 없어 기존 테스트
타깃부터 `no such module 'XCTest'`로 중단됐다. 제품 모듈의 컴파일 오류가 아니다.

### 해결

- 로컬에서는 `swift build`와 일반/Native compilation condition 각각의
  `swiftc -typecheck`로 소스 컴파일을 우선 검증한다.
- XCTest와 실제 앱 번들 빌드는 전체 Xcode가 있는 일반 CI 및 별도 Native Local
  CI에서 실행한다.
- 전체 Xcode가 설치된 장비에서는 `xcode-select`가 그 Xcode를 가리키는지 확인한
  뒤 `swift test` 또는 각 Xcode 스킴의 테스트를 실행한다.

## wallpaper index를 쓴 뒤 `WallpaperAgent` 종료

### 시도

Native Local이 사용자 `Index.plist`를 원자적으로 교체한 다음 실행 중인
`WallpaperAgent`를 종료해 새 설정을 읽게 했다.

### 결과

실제 Mac에서 system asset과 manifest는 정상 등록됐지만, 종료 직전 에이전트가
메모리에 있던 이전 상태를 파일에 다시 기록했다. 사용자 journal은 `active`인데
현재 choice는 기본값으로 돌아가는 거짓 성공 상태가 재현됐다.

### 해결

- 기존 `WallpaperAgent`에 먼저 `SIGSTOP`을 보내 이전 상태의 추가 기록을 막는다.
- 정지된 동안 user index를 원자적으로 교체한 뒤 해당 PID를 `SIGKILL`하여 launchd가
  새 파일로 재시작하게 한다.
- system manifest 적용 직후에는 `idleassetsd`의 SQLite/WAL에 해당 transaction의
  새 asset ID가 나타날 때까지 기다린 뒤 user index를 변경한다. 준비 전에
  `WallpaperAgent`를 시작하면 수 초 뒤 12개 choice가 `default`로 되돌아갔다.
- 재시작 뒤 30초 동안 모든 기존 wallpaper choice의 asset ID를 계속 재검증하고,
  한 번이라도 유지되지 않으면 성공으로 반환하지 않고 `recoveryRequired`로 기록한다.
- 실제 Mac에서 DB 인덱싱 완료 뒤 적용하면 1/5/10/20/30/40초 시점 모두 12개
  display/Space/Desktop/Idle choice가 같은 새 asset ID를 유지하는 것을 확인했다.

## 수동 `swiftc` 앱 조립에서 asset catalog 생략

### 시도

전체 Xcode 없이 Native Local 앱 실행을 먼저 확인하면서 실행 파일과 plist만 직접
조립했다.

### 결과

앱 기능은 실행됐지만 `AppIcon`과 런타임 아이콘 resource가 번들에 없어 일반 기본
아이콘으로 보였다.

### 해결

`scripts/build-native-local.sh`가 모든 앱 아이콘 크기로 `.icns`를 만들고 메뉴 막대
이미지와 localization을 포함하며, ad-hoc 서명과 `codesign --verify --deep --strict`까지
수행하도록 통합했다.

## 원본 wallpaper plist를 dictionary로 다시 직렬화해 복원

### 시도

현재 user index가 적용 직후 hash와 동일한 경우에도 백업 plist를 dictionary로
읽은 다음 새 binary plist로 직렬화해 복원했다.

### 결과

의미상 같은 값이어도 plist object 순서와 binary encoding이 달라질 수 있어 수동
round-trip 검사가 `index=false`를 반환했다. 검증 프로그램은 이 결과로 종료됐다.

### 해결

현재 hash가 적용 기록과 같으면 `Index.original.plist`의 검증된 원본 bytes를 그대로
원자적으로 쓴다. 외부 변경 때문에 hash가 다를 때만 구조를 해석해 Hikari-owned
choice를 선택적으로 복원한다.

## Xcode tool 타깃의 `main.swift`에서 `@main` 사용

### 시도

one-shot tool entry를 `Sources/HikariNativeTool/main.swift`에 두고 `@main` 구조체로
선언했다. SwiftPM과 로컬 빌드 스크립트는 `-parse-as-library`를 사용해 통과했다.

### 결과

Xcode 16.4는 이름이 `main.swift`인 파일을 top-level entry로 취급하므로 `@main`
선언과 충돌해 Native Local CI Debug build가 실패했다.

### 해결

동작 코드는 유지하고 파일명을 `HikariNativeTool.swift`로 변경했다. SwiftPM, 직접
`swiftc`, Xcode가 모두 같은 `@main` entry 규칙을 사용하게 한다.

## 저장소 루트에서 release ZIP checksum 생성

### 시도

package job이 `shasum -a 256 dist/Hikari-macOS-portable.zip` 출력 전체를
`.sha256` asset으로 저장했다.

### 결과

hash 값은 정확했지만 checksum 안의 파일명이 `dist/...zip`이 됐다. GitHub Release
두 파일을 같은 폴더에 내려받고 README 명령을 실행하면 해당 하위 경로가 없어
`FAILED open or read`로 실패했다.

### 해결

`dist` 디렉터리 안에서 ZIP basename을 hash하고, 업로드 전에 같은 `.sha256` 파일로
CI가 `shasum -a 256 -c`를 실행한다. push된 v0.3.0 태그는 변경하지 않고 v0.3.1로
후속 릴리스한다.

## Native 적용 직후 30초 검증만으로 이후 잠금도 정상이라고 판단

### 관찰

active transaction의 12개 display/Space/Desktop/Idle choice와 MOV hash는 모두
정상이었지만 반복 잠금 뒤 화면이 검게 남았다. unified log에서 첫 잠금은 실제
frame을 출력했으나 unlock ramp-down 중 `WallpaperVideoCore.VideoSampleReadingErrors`
Code 4가 발생했다. 같은 `WallpaperVideoExtension` 프로세스는 이후 잠금에서
`Play Called`만 받고 frame을 enqueue하지 못했다.

또한 최초 적용 뒤 연결된 display나 새 Space가 만드는 choice는 30초 안정화 검증의
대상이 아니므로 mapping 일부가 나중에 달라질 수 있다.

### 해결

- 일반 wallpaper는 콘텐츠가 있는 동안 5초마다 display topology와 실패한 player를
  조정한다. `SuspendingClock`을 사용해 Sleep 동안 missed tick을 몰아서 실행하지 않는다.
- Native Local은 5초마다 user choice mapping을 읽되 drift가 있을 때만 `WallpaperAgent`를
  정지한 상태로 choice를 다시 적용한다. privileged helper와 system write는 반복하지 않는다.
- 새 topology의 원래 choice는 exact path restore overlay에 기록한 다음 교체하고,
  restore 시 현재 topology에 선택적으로 병합한다.
- active transaction이 있으면 앱 시작과 매 unlock 뒤 user `WallpaperAgent`를 한 번
  종료해 launchd가 video extension을 새로 구성하게 한다. 잠금 상태나 고정 주기마다
  renderer를 반복 종료하지 않는다.

## macOS 26 user Aerial transaction에서 renderer 새로 시작을 건너뜀

### 관찰

활성 transaction의 manifest, staged media 및 모든 `Linked` choice가 정상인데도
다음 잠금 화면이 검게 표시됐다. 앱 시작과 unlock 후 실행되는 renderer refresh가
legacy backend에만 제한돼 macOS 26 user Aerial backend에서는 실행되지 않았다.

### 해결

backend와 무관하게, active transaction이 있고 시작에 의한 refresh가 요청된 경우
`WallpaperAgent`를 한 번 새로 시작한다. unlock 뒤에는 Lock Screen 전환이 끝난
뒤에만 같은 refresh를 실행한다. mapping을 재조정해 이미 agent를 교체한 경우에는
중복 실행하지 않으며, 잠금 중 또는 주기 maintenance에서는 재시작하지 않는다.

## Lock Screen 영상의 movie header를 media 뒤에 둠

### 관찰

활성 Hikari 영상은 66MB 4K H.264 파일의 마지막에 `moov` movie header가 있었다.
Lock Screen extension이 cold start에서 이 header를 찾으려면 media payload를 먼저
읽어야 하므로 첫 프레임 표시가 늦어질 수 있었다.

### 해결

Native Lock 준비 단계의 passthrough export에 fast-start 최적화를 사용한다. 영상
codec·해상도·화질은 유지하면서 movie header와 track index를 파일 앞쪽으로 옮긴다.
이미 적용된 transaction의 hash-보호 media는 자동으로 덮어쓰지 않으며, Restore 후
같은 영상을 다시 Apply할 때 새 레이아웃이 사용된다.

## unlock을 display recovery로 처리

### 관찰

잠금 해제 알림 뒤의 보조 확인이 display recovery를 호출해 3회에 걸쳐 desktop
window와 `AVPlayerLayer`를 재생성했다. Lock Screen surface가 사라지는 동안 이
재생성이 겹치면 해제 직후 검은 프레임이 번쩍였다.

### 해결

unlock 뒤에는 재생 정책만 한 번 더 확인하고 desktop surface를 재생성하지 않는다.
실제 잠자기 복귀, 디스플레이 변경 및 Space 전환의 display recovery는 유지한다.

## 상태 항목 symbol effect를 비반복 옵션으로만 변경

### 시도

메뉴 막대 반짝임의 `.repeating` 옵션만 제거하고 `isActive: true` 기반의 symbol
effect를 유지했다.

### 결과

macOS 26에서 `isActive`가 true인 동안 `RBSymbolAnimator`와 SwiftUI display list
렌더링이 계속 실행됐다. 4K 영상 재생 중 CPU 표본이 다시 약 16~21%까지 올라가
상태 항목의 지속 비용을 제거하지 못했다.

### 해결

메뉴 막대 반짝임을 정적 symbol로 표시한다. 아이콘 크기와 반짝임의 위쪽 offset은
유지하면서 SwiftUI의 지속 animation transaction을 만들지 않는다.

## macOS 26에서 macOS 15의 Native catalog transaction을 그대로 활성화

### 시도

macOS 26.6.1의 manifest schema version 1과 user index의 기본 choice 구조가
읽기 전용 검사와 격리된 Apply → Restore 복사본 검증을 통과한 것을 근거로, 새
wallpaper extension lifecycle에 맞춰 catalog host 재시작과 option-value 정규화를
더한 뒤 실제 local Apply를 한 번 실행했다.

### 결과

system manifest와 Hikari asset은 생성됐지만 macOS가 새 user wallpaper mapping을
유지하지 않아 30초 안정화 검증이 `wallpaperMappingRejected`로 실패했다. 앱은
`recoveryRequired`를 기록했다. 즉 schema가 읽힌다는 사실만으로 실제 system
catalog의 인덱싱·선택 유지까지 호환된다고 볼 수 없었다.

### 해결

- macOS 26의 system write 허용을 즉시 제거하고 macOS 15 전용 guard를 유지한다.
- 즉시 Restore를 실행해 manifest의 Hikari asset/category를 제거하고, user index에
  staged asset 참조가 남지 않았으며 transaction journal이 `restored`로 끝난 것을
  확인한다.
- 추후 재시도는 macOS 26 extension이 공식적으로 제공하는 catalog refresh 또는
  selection API를 확인하고, 실제 Apply → lock → unlock → Restore 왕복이 성공한
  뒤에만 허용한다.

### 후속 조사와 수정된 해결

macOS 26에서 실제로 동작 중인 별도 로컬 Aerial 클라이언트를 읽기 전용으로
조사한 결과, 새 extension은 root-owned legacy catalog 대신 현재 사용자의
`~/Library/Application Support/com.apple.wallpaper/aerials`를 읽는다. 동영상과
미리보기를 그 store에 두고, schema version 1 `entries.json`에 `file://` URL의
asset/category를 병합한 다음 `Index.plist`의 `Linked` choice만 새 `assetID`로
바꾸면 선택값이 유지됐다. `Desktop`과 `Idle` choice는 유지됐다.

따라서 macOS 15 root transaction을 macOS 26에 되살리지 않는다. Hikari에는 별도
user Aerial transaction을 구현하고, 원본 manifest/index bytes와 hash를 journal에
보관한다. 격리된 임시 store에서 Apply → Linked 검증 → Restore 왕복은 통과했지만,
Hikari 실제 장비 적용 전에는 같은 저장소를 변경하는 다른 도구를 종료하거나
복원해 동시 transaction을 피한다.

## 디스플레이 topology 안정화 중 wallpaper surface를 반복 재생성

### 관찰

외부 요인으로 디스플레이 번호나 연결 상태가 바뀌면 WindowServer가 여러 화면
parameter 알림을 연속해서 보냈다. 각 확인에서 wallpaper 창과 `AVPlayerLayer`를
다시 만들면서 영상이 여러 번 멈췄다가 다시 시작했고, 화면마다 재생 위치도
처음으로 돌아갈 수 있었다.

### 원인

초기 알림은 디스플레이 membership와 geometry만 바뀐 불안정한 snapshot일 수 있다.
이 단계에서 `AVPlayer` 기반 surface까지 재생성하면 다음 알림이 도착할 때마다
현재 재생 세션을 해제하고 새로 만들게 된다.

### 해결

- 초기 display recovery pass에서는 기존 session을 유지한 채 display topology만
  동기화하고, 최종 안정화 pass에서만 surface를 한 번 재생성한다.
- rebuild 전에 대표 session의 유효한 playback position과 재생 의도를 저장하고,
  새 session을 만든 뒤 모든 display에 position을 복원한 다음 재생을 재개한다.
- `DisplayRecoveryPolicy`와 모든 session의 `seekAll` 동작을 단위 테스트로 고정해
  topology 확인 횟수와 playback 복원 규칙이 다시 합쳐지지 않도록 한다.

## 디스플레이 전환의 Space 알림을 독립적인 Space 전환으로 처리

### 관찰

디스플레이 전환의 최종 pass에서 전체 wallpaper surface를 재생성하지 않도록 수정한
뒤에도 1개와 2개 디스플레이 사이를 전환하면 기존 화면이 검게 번쩍였다. 2026-08-29
실행 로그에서 AppKit의 연속 display configuration 변경 뒤 Hikari의 CoreMedia video
target이 `2 → 1`, `1 → 2`로 topology를 따라간 다음 다시 `2 → 1 → 0`으로 모두
제거됐고, 새 video receiver 두 개가 만들어진 뒤에야 첫 프레임이 출력됐다.

### 원인

macOS는 디스플레이를 연결하거나 해제할 때 per-display Space도 함께 materialize하며
`activeSpaceDidChange`를 보낼 수 있다. Hikari의 display recovery와 Space recovery는
서로 독립된 task였으므로, display 경로가 기존 surface를 보존해도 Space 경로의 최종
pass가 `rebuildWindowsIfContentAvailable`을 호출해 모든 `AVPlayerLayer`를 떼었다가
다시 붙였다. display final-pass만 고친 이전 접근은 이 교차 알림을 처리하지 못했다.

### 해결

- display configuration recovery와 active-Space recovery의 겹침을
  `DisplaySpaceRecoveryState`로 추적한다.
- display 전환에서 파생된 Space recovery의 final pass는 전체 surface rebuild 대신
  all-Spaces membership과 topology만 다시 확인한다.
- 디스플레이 전환과 무관한 실제 Space 변경은 기존처럼 settled pass에서 surface를 한
  번 재생성한다.
- display와 Space 알림의 두 발생 순서 및 이후 독립 Space 전환을 단위 테스트로 고정한다.

## predecessor 저장소 URL을 directory hint 없이 직접 비교

### 시도와 결과

pre-Hikari 저장소의 탐색 우선순위를 검사하는 테스트에서 expected URL 일부를 일반
path component로 만들고, resolver는 `isDirectory: true` URL을 반환하게 했다. 두 URL은
같은 파일시스템 경로를 가리켰지만 Foundation URL의 directory 표시 차이로 trailing
slash가 달라져 equality 검사가 실패했다.

### 해결

expected URL도 `isDirectory: true`로 구성해 resolver 계약과 맞췄다. 실제 migration은
기존처럼 입력 URL을 `standardizedFileURL`로 정규화한 뒤 canonical/source 충돌을
검사하며, 문자열 trailing slash에 의존하지 않는다.

## 2026-12-20 겨울 배경화면 검증 환경

- 제한된 실행 환경에서 Metal 장치와 AVFoundation 인코더를 사용할 수 없어
  Swift CPU 렌더링과 FFmpeg HEVC 인코딩으로 4K 영상을 생성했다.
- Command Line Tools 환경에 XCTest가 없어 설치 시나리오를 별도 Swift 실행 파일로
  검증했다. 정식 테스트는 Xcode가 있는 환경에서 실행한다.

## 2026-12-20 macOS 27에서 Aerial 재선택 후에도 남는 경고

- 일반 Sequoia에서 Apple Aerial로 전환하면 제공자와 에셋 ID는 정상화되지만
  기본 배치일 때 옵션 내부의 values가 비어 있을 수 있다. 재선택만으로 해결되지 않았다.
- 복사본에 FillScreen을 넣으면 검사가 통과하는 것을 확인했다. 실제 시스템 파일에
  임의 값을 추가하지 않고 검증기에서 관측된 기본 배치를 허용했다.
- #98은 별도 실험 앱으로, 정식 앱의 Native Lock 검증 경로를 교체하지 않았다.

## 2026-12-20 시스템 배경화면 확장 통합

- Command Line Tools의 Swift 컴파일러에는 SwiftUI State 매크로가 없어 앱 전체의 형식 확인을 마칠 수 없었다. 앱 빌드는 Xcode CI에서 실행한다. 확장 및 설정 모델 검사는 로컬에서 별도로 실행했다.
- codesign이 출력하는 기본 권한 표시 형식은 plist로 읽을 수 없었다. 서명된 확장의 권한 검사는 --xml 형식을 명시한다.
