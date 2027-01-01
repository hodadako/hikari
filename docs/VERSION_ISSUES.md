# 버전별 이슈 및 검증 기록

최신 항목을 위에 추가한다. 각 릴리스에는 사용자 영향, 원인, 조치, 검증, 남은 제약을 기록한다.

## Hikari v0.7.4 (44) — 잠금 화면 영상 변경과 잠자기 복귀

- 영상 변경 뒤 약 30초의 검증 기간에 잠금 해제 요청이 사라질 수 있었다. 새 매핑을
  기록한 시점부터 해제 요청을 보존한다. 검증과 마지막 해제 후 2초 대기가 모두 끝나면
  대기 중인 마지막 선택을 우선한다. 설정에서 확인 중인 변경과 다음 적용 대상을 구분한다.
- 잠자기 복귀와 Space 알림이 겹칠 때 잠금 중에도 데스크톱 영상 레이어를 교체하던
  경로를 정리했다. 화면 구성과 세션이 안정되면 한 번만 교체한다. 잠금 해제 시
  재생 재개를 늦추던 중복 예약과 반복 재생 요청을 제거했다.
- #111은 화면 보호기 종료 알림을 놓친 뒤 앱 활성화로 일시 정지 상태가 해제되는지 검증한다.
- macOS 27.2.1에서 SDK 26.5로 앱을 컴파일하고 독립 실행 검사로 알림 순서 9건과
  갱신 일정 6건을 확인했다. 모의 알림부터 상태 콜백까지의 지연은 약 480ms에서 127ms로
  줄었다. 실기기에서 잠금 화면의 실제 표시 시간, 영상 전환과 반복 잠금 동작은 추가 확인이 필요하다.

## Hikari v0.7.3 (43) — 잠자기 복귀 시 데스크톱 영상 레이어 교체 보류

- macOS 26에서 일반 잠금은 바로 표시되지만 잠자기 후 키 입력부터 비밀번호 입력창이
  보이기까지 2~3초가 걸린다는 보고가 있었다. 기존에는 잠금 중에도 디스플레이 구성이
  안정되면 데스크톱의 교체용 영상 레이어를 준비했다.
- #109에서 화면 구성을 계속 추적하되 잠자기 복귀로 요청된 레이어 교체는 잠금 및 화면
  보호기가 끝나고 구성이 안정되면 한 번 실행한다. 화면 보호기 실행 상태가 이미 꺼져
  있으면 실행 중인 앱 목록 조회를 생략한다. Native Lock 영상 형식은 유지한다.
- #107에서 기본 모드와 시스템 배경화면 베타 설정 안내를 갱신했다. #108에서 문서만
  바꾸는 PR에도 Swift CodeQL 검사를 실행하도록 했다.
- 잠금 중 복구 보류 및 해제 후 중복 실행 방지 테스트를 추가했다. #109 CI 재실행과
  병합 후 main 8c3c375의 CI 및 CodeQL이 통과했다. macOS 26 실기기에서 비밀번호
  입력창 표시 시간과 잠금 해제 후 첫 프레임 시간의 전후 비교는 남아 있다.

## Hikari v0.7.2 (42) — 시스템 배경화면의 회전 영상과 다중 화면 재생

- #105에서 회전 정보만 있는 세로 영상이 가로로 재생되는 문제와 화면마다 같은 영상을
  따로 디코딩하던 문제를 수정했다. 시스템 배경화면은 계속 선택형 베타로 제공한다.
- macOS 26·27용 확장에서 같은 프로세스의 활성 화면이 플레이어와 프레임을 공유한다.
  정지 미리보기만 남으면 디코더를 해제한다. 같은 영상으로 복귀하면 재생 위치를 복구한다.
- 회전 정보가 있는 영상에만 트랙 변환을 적용한다. 공유 폴더의 변경을 관찰해 선택, 일시정지,
  맞춤 변경을 반영한다. 폴더를 열 수 없는 동안에만 주기적으로 다시 시도한다.
- macOS 27.2.1의 임시 저장소에서 번들 4K 영상과 90도 회전 사본으로 두 레이어의 프레임 공유,
  반복, 일시정지, 교체, 선택 철회, 재생 위치 복구와 폴더 재생성을 확인했다.
  실제 잠금 화면 전환, 외장 디스플레이, 전력 소비와 macOS 26 실기기 검증은 남아 있다.
- 같은 코드에서 두 레이어에 플레이어를 각각 할당한 경우와 공유한 경우를 비교했다.
  Apple Silicon에서 번들 MidnightWindow 영상을 6초씩 세 번 재생했다. 테스트 프로세스의
  최대 RSS 중앙값은 40.3 MiB에서 36.7 MiB로, CPU 시간 중앙값은 0.40초에서 0.27초로 줄었다.
  공유한 경우 두 레이어에서 관찰한 프레임은 매회 일치했다(174회, 174회, 140회).
  별도 미디어 서비스와 WindowServer 비용은 이 수치에 포함되지 않는다.
- #105의 macOS 15·27 빌드와 테스트, macOS 26 ARM64·Intel 미디어 검사, 배포 패키징과
  CodeQL이 통과했다. macOS 27에서 회전 영상의 합성 크기와 선택 교체·철회도 확인했다.
- XcodeGen이 생성한 앱과 확장의 Debug·Release 설정이 모두 0.7.2 (42)이고,
  두 번들의 Info.plist가 해당 버전 설정을 참조하는지 확인했다.

## Hikari v0.7.1 (41) — 시스템 배경화면 선택 철회와 스냅샷

- #103의 시스템 배경화면 선택 철회, 표면별 스냅샷, 정리 오류 표시 수정본을 포함한다.
- #104의 macOS 15·27 빌드·테스트, macOS 26 미디어 회귀, CI Gate 및 CodeQL이 통과했다.
  후보 ZIP의 SHA-256, 앱·확장 서명과 버전, Universal 실행 파일 3개, 확장 권한과 기본 미디어를 확인했다.
- `v0.7.1` 태그의 다섯 환경 검사와 게시가 완료됐다. 앱의 업데이트 코드로 내려받은 공개 ZIP과
  체크섬이 태그 빌드의 파일과 일치했다. 앱과 확장의 버전 및 서명도 확인했다.
- 시스템 배경화면은 선택형 베타다. macOS 26·27에서 실제 앱의 잠금·해제, 종료·재시작,
  이전 모드 복귀와 전력 비교가 남아 있다. 회전 정보만 있는 세로 영상은 가로로 표시될 수 있다.

## Hikari v0.7.0 (40) — 시스템 배경화면 확장 베타 후보

- macOS 26·27에서 선택 가능한 확장을 정식 앱 타깃에 포함한다. 기존 경로가 기본이며 macOS 15 동작은 유지한다.
- 사용자 선택으로 기존 Aerial 작업을 복원한 뒤 시스템 설정에서 Hikari를 선택해야 한다. 현재 영상과 썸네일만 전용 폴더에 연결한다. 앱 종료 뒤에도 마지막 영상이 표시될 수 있다.
- 로컬에서 확장 서명, macOS 27.2.1 설정 모델 디코딩, 임시 폴더의 선택 전환·해제와 실패 복구를 확인했다.
- 정식 태그 전 macOS 26·27에서 실제 서명된 앱의 선택, 잠금·해제, 활성 영상 교체, 종료·재시작, 전력 사용량과 원래 모드로 돌아가기를 검증한다. #98의 별도 앱 재생 결과와 구분한다.

## Hikari v0.6.4 (39) — macOS 27 Aerial 기본 배치 인식 (2026-12-20)

- macOS 27.2.1에서 ‘세쿼이아의 일출’을 선택해도 잠금 화면을 설정할 수 없는 경우를 수정했다.
  기존 검사는 명시적 배치 ID를 요구했다. 이제 Apple Aerial의 바이너리 옵션이 정확히
  `{values: {}}`인 경우도 허용한다. 손상된 배치, 알 수 없는 제공자와 에셋은 계속 거부한다.
- 복원할 작업이 없을 때는 설정 하단의 복원 안내를 표시하지 않는다.
- 실제 시스템 설정을 읽기 전용으로 검사해 변경 전 오류와 변경 후 ready 상태를 확인했다.
  임시 저장소에서 적용과 원본 복원, 잘못된 옵션 거부를 검증했다. 실기기 잠금 화면 재생은
  이 검사에 포함하지 않았다. 일반 Sequoia 배경은 여전히 Apple Aerial로 전환해야 한다.

## Hikari v0.6.3 (38) — 크리스마스의 창가 (2026-12-20)

- 12월에 새 라이브러리를 만들면 크리스마스 영상을 데스크톱에서만 자동 재생한다.
  그 외에는 비 오는 밤의 창가로 시작한다. 두 영상은 일 년 내내 선택할 수 있다.
- 영상별 설치 기록을 분리해 업데이트 시 기존 선택, 일시정지, 삭제 상태를 보존한다.
  월이 바뀌어도 중단된 설치를 먼저 복구한다.
- 4K HEVC 30fps 무음 영상 480프레임을 디코딩했다. 로컬 Swift 실행 파일에서
  12월·1월 첫 실행, 삭제와 일시정지 보존, 연말 설치 복구를 확인했다.
  XCTest 전체 실행과 앱 번들 검증은 macOS CI에서 확인한다.

## Hikari v0.6.2 (37) — UI 및 디스플레이 안정화 (2026-12-14)

- macOS 실사용 로그에서 SwiftUI의 view-update 중 상태 발행 경고와 디스플레이 전환 중 WindowServer 오류가 관찰됐다. 호출 스택이 없어 정확한 원인은 아직 확정되지 않았다.
- 하위 모델 및 계산 속성 갱신을 다음 메인 큐 실행으로 모으고, 동일한 재생 상태와 일시정지 사유의 재발행을 줄인다. 팝오버를 닫은 후 설정 창을 다음 메인 큐에서 표시한다.
- 화면의 visibleFrame 또는 주 디스플레이 지정만 변경되면 영상 표면을 다시 배치하지 않는다. 실제 프레임이나 배율 변경은 기존대로 처리하고, 표시 가능한 세션이 생기거나 사라질 때 UI를 갱신한다.
- AVPlayerLooper와 Native Lock, 사용자 라이브러리 저장 형식은 유지한다. Wallpaper Extension 실험(#98)은 이 릴리스에 포함하지 않는다.
- 회귀 테스트를 추가했다. CI 및 macOS 15/26/27 실기기에서 메뉴 클릭, 외장 모니터 변경, 절전 복귀, 잠금 해제 재생을 확인해야 한다.

## Hikari v0.6.1 (36) — 업데이트 확인창 문구 정리 (2026-12-09)

- 이전 배경화면을 복원하는 업데이트 확인창에서 macOS 15 관리자 승인에 관한 마지막 문장을 한국어와 영어 모두에서 삭제했다.
- 두 언어의 문자열 파일을 검사하고, 앱이 사용하는 번역 키와 버전 표시용 `%@`가 일치하는지 확인했다.

## Hikari v0.6.0 (35) — 기존 라이브러리에도 기본 배경화면 제공 (2026-12-08)

- 새 사용자에게는 ‘비 오는 밤의 창가’를 데스크톱 기본 영상으로 재생한다. 기존
  사용자는 썸네일이 있는 일반 라이브러리 항목에서 바로 선택할 수 있다. 기존 선택,
  일시정지 상태, 이미 가져와 이름을 바꾼 동일 영상은 보존한다.
- 이번 버전에서 제공 기록 저장까지 마친 뒤 삭제하면 삭제 상태가 유지된다. 등록 중
  저장 오류가 발생하면 다음 실행에서 재시도하므로 삭제한 영상이 다시 나타날 수 있다. 이전 버전에서 삭제한 영상은 제공 기록이 없어 업데이트 때 한 번 나타날 수 있다.
- 첫 설치가 중단된 사이 사용자가 라이브러리를 저장했으면 복구하는 첫 실행에
  사용자 설정을 보존하면서 기본 영상을 목록에 추가한다. 이미 저장된 기본 항목은
  제공 기록만 복구한 뒤 설치 대기 표시를 지워, 이후 삭제가 유지되도록 한다.
- 기능 검증에서 로컬 테스트 180개가 통과했고 격리된 앱으로 새 설치의 자동 재생과
  기존 사용자 선택 보존을 확인했다. v0.5.13에서 알림을 허용한 사용자는 자동 업데이트 확인 시
  새 버전 알림을 받는다. 기존 앱은 끝자리 0을 생략해 v0.6으로 표시한다.
- 태그 게시 후 실제 ZIP의 버전·서명·체크섬과 번들 미디어를 검증하고 결과를
  릴리스 노트에 기록한다.

## Hikari v0.5.13 (34) — 첫 실행 기본 배경화면 (2026-12-07)

- 새 사용자 저장소에서 ‘비 오는 밤의 창가’를 데스크톱에 자동 재생한다.
  앱에 영상과 썸네일을 포함해 인터넷 연결 없이 시작할 수 있다.
  번들 영상은 3840×2160, 30fps, 16초 무음 HEVC다.
- 업데이트 시 기존 라이브러리와 재생 설정은 유지한다. 기본 영상을 삭제하면
  다음 실행에서 다시 추가하지 않는다. 첫 자동 선택은 잠금 화면을 변경하지 않는다.
- 첫 복사가 중단되면 다음 실행에서 재시도한다. 그 사이 사용자가 저장한
  라이브러리가 있으면 이를 우선한다.
- 기능 PR #91에서 로컬 테스트 177개와 병합 후 macOS 15·26·27 CI를 통과했다.
  격리된 앱으로 첫 실행 재생, 일시정지 유지, 삭제 후 재실행, 복사 실패 후
  재시도를 확인했다. 배포 패키징 검사는 ZIP에 넣을 앱의 MP4·JPEG를 Git 원본과 비교한다.
  태그 게시 후에는 GitHub Release에서 ZIP을 다시 내려받아 체크섬·서명·번들 버전과
  두 미디어 파일을 검증한다. 최종 결과는 해당 릴리스의 배포 안내에 기록한다.

## Hikari v0.5.12 (33) — 메뉴에서 반복 재생 전환 (2026-12-06)

- 재개 후 플레이어의 상태 알림이 메뉴에 전달되지 않아 ‘배경화면 재생’이
  그대로 남았다. 버튼과 아이콘은 클릭 직후 다음 동작을 표시한다. 상단 상태와
  메뉴 막대 아이콘은 플레이어 변경 알림을 구독한다. 연속 클릭 중 대기한
  콜백은 실행 시점의 플레이어 상태를 읽는다. 자동 일시정지 정책은 유지한다.
- 메뉴에서 Native Lock 문구와 ⌃⌘Q 안내 행을 제거했다. 잠금 화면 동작은 유지한다.
- macOS 27.2.1 ARM64, Xcode 26.6에서 빌드한 테스트 번들 4개를 직접 실행해
  172개가 통과했다. 반복 재개 알림과 마지막 클릭 후 상태를 검사하는 테스트를 추가했다.
- 격리된 Release 진단 앱에서 4K H.264 영상으로 열린 메뉴 버튼을 50회 눌렀다.
  수정 전 재개 25회 모두 버튼 갱신이 누락됐다. 수정 후 일시정지·재개 50회
  모두 버튼과 상단 상태가 갱신됐다. 재개 입력부터 SwiftUI 문구 계산까지
  중앙값은 버튼 3.1ms, 상단 상태 15.4ms였다. 실제 모니터 표시 시각은 측정하지 않았다.

## Hikari v0.5.11 (32) — 영상 검색과 아이콘 미리보기 (2026-11-26)

- 검색창 왼쪽에서 입력을 시작하며 지우기 버튼이 나타나도 입력 영역의 너비를 유지한다.
  입력이 0.2초 멈추면 영상 목록을 갱신하고 검색어를 지우면 바로 전체 검색 결과로 돌아간다.
- 설정에 표시하는 기본 메뉴 막대 아이콘은 실제 재생 중 표시와 같은 모니터와 반짝임을 사용한다.
  앱과 메뉴 막대의 사용자 지정 칸에는 `+` 아이콘 아래에 기본 아이콘과 같은 높이로 ‘사용자 지정’을 표시한다. 누르면 해당 이미지 선택 창이 바로 열린다.
- ARM64 로컬 Release 빌드의 앱 번들에서 버전 0.5.11과 빌드 번호 32를 확인했다.
  내장 도구를 포함한 코드 서명 검증도 통과했다.

## Hikari v0.5.10 (31) — 영상 라이브러리 보존과 잠금 화면 연속 선택 (2026-11-23)

- 기존에는 손상된 `contents.json`을 빈 목록으로 열어 다음 가져오기에서 덮어쓸 수 있었다.
  이제 파일이 없을 때만 빈 라이브러리로 시작한다. 읽기나 디코딩에 실패하면 파일 경로와
  복구 안내를 표시하고 가져오기를 중단한다. 새 목록 저장에 실패하면 방금 가져온 사본을 정리한다.
- 삭제할 항목을 먼저 기록한 뒤 목록을 원자적으로 저장하고 관리 사본을 정리한다.
  앱을 다시 열면 정상적으로 읽은 목록을 기준으로 중단된 삭제를 확인한다.
  목록에 남은 영상은 보존하고, 삭제가 확정된 항목만 정리를 재시도한다.
- 같은 크기의 사본만 중복 검사 대상으로 삼고 SHA-256을 캐시한다. 기존 영상도 첫 비교 후
  캐시를 사용한다. 파일 크기·수정 시각·inode가 달라지면 다시 계산한다.
  새 관리 사본의 해시는 복사본에서 직접 계산한다. 가져오는 동안 원본과 사본의 크기나
  해시가 달라지면 복사본을 기준으로 중복 여부를 다시 검사한다.
- macOS 26·27에서 잠금 화면 적용 중 다시 영상을 선택하면 마지막 선택을 보관한다.
  진행 중인 적용이 성공하고 세션이 깨어 있고 잠금이 풀렸을 때 현재 선택을 다시 확인한다.
  적용 실패, 수동 Restore, 앱 업데이트는 대기 중인 요청을 취소한다.
- macOS 27.2.1 ARM64, Xcode 26.6에서 전체 Xcode 테스트 169개가 통과했다(실패·건너뜀 0).
  추가한 7개 회귀 테스트는 목록 손상, 삭제 실패·중단 복구, 중복 검사, 복사 도중 원본이
  같은 크기의 다른 영상으로 바뀌는 경우, 잠금 화면 연속 선택을 확인한다.
  Debug 앱 번들의 버전은 0.5.10 (31)이다. 실제 잠금 화면에서 연속 선택 결과를 확인하는
  수동 검증은 남아 있다.

## Hikari v0.5.9 (30) — Universal 배포 패키징 수정 (2026-11-22)

- v0.5.8 태그의 CI는 성공했지만 실제 portable ZIP의 앱과 helper에는 ARM64만
  들어 있었다. 릴리스는 초안 상태로 보존하고, 새 태그로 PR #83의 macOS 26
  temporal HEVC 준비 개선을 배포한다.
- macOS 15 ARM64의 Release 패키징에서 generic macOS 목적지와 ARM64·x86_64를
  명시한다. 압축 전에 두 실행 파일의 두 아키텍처 및 최소 OS 15.0,
  번들의 버전·빌드 번호·식별자를 검사한다. 버전 설정 또는 배포 워크플로가
  바뀌는 PR도 같은 패키징을 실행한다.
- 15의 Native Lock은 기존 명시적 Apply/Restore와 passthrough를 사용한다.
  임시 레거시 저장소에서 temporal HEVC의 원본 SHA-256과 60/60프레임의
  temporal 정보가 왕복 중 보존됐고, 변조한 영상은 거부됐다.
  15 실제 잠금 전환의 검증은 남아 있다.
- 26의 신규 Native Lock 영상 준비에는 temporal HEVC 지원 하드웨어가 필요하다.
  27의 기존 Native Lock 경로는 활성 상태다. 실제 반복 잠금과 물리 Intel 장비의
  인코딩 검증은 남아 있다.

## Hikari v0.5.8 (29) — macOS 26 temporal 영상 준비 및 반복 잠금 예방 점검 (2026-11-21)

- 사용자 요청으로 PR #83을 병합하고 0.5.8 (29), 새 태그 `v0.5.8`로 배포한다.
  기존 태그를 이동하지 않으며 최소 macOS 15.0, bundle identity, Universal 앱/helper,
  업데이트 ZIP/checksum 및 27 Native Lock 활성화 정책을 유지한다. 기능 제공과 실제
  잠금 화면의 완전한 해결 확인을 구분하며 아래 미검증 항목을 릴리스에도 명시한다.

### 보고 및 근거

- 0.5.7, Tahoe 26.6.2/M4 Pro에서 잠금 → 해제 → 1초 이내 잠금 시 두 번째
  잠금 화면이 계속 검다. 해제하면 데스크톱은 정상이다. 실제 26 장비의 reader 로그는
  아직 확보하지 않았으므로 원인 확정이나 해결 완료로 기록하지 않는다.
- 26은 Main10-only, 27은 temporal encoder였다는 코드 차이와, 26.4.1에서 temporal
  정보 누락을 관찰한 외부 실험을 확인했다. Apple 공개 API 설명, 외부 관찰 및 이번
  사용자의 증상을 [조사 문서](NATIVE_LOCK_BLACK_SCREEN.md)에 구분했다.

### 변경

- 26도 기존 공개 VideoToolbox temporal encoder를 사용하고 `tscl`/`tsas` description과
  mapping을 검사한다. 구형 26 cache version은 재사용하지 않으며 27의 version은 유지한다.
- 같은 content ID라도 active staged media 형식이 구형이면 먼저 새 private cache를 준비하고,
  성공 후 기존 Restore/Apply로 교체한다. 변환 실패·취소에는 기존 active state를 보존하고,
  Restore 실패 시 새 Apply를 실행하지 않는다. journal schema, 백업·hash·소유권·OS 검사 및
  selective Restore 정책은 변경하지 않는다. 신규 변환에는 호환되는 하드웨어 encoder가 필요하다.
- 2초 monotonic 대기, 재잠금 취소, 잠금 중 process 제어 금지는 유지한다. 데스크톱
  공유 AVPlayer/창 수, Pause·음소거, macOS 15 passthrough와 최소 지원 버전은 그대로다.
- 코드 PR에서 기존 15/27 검사에 추가로 `macos-26`·`macos-26-intel`의 격리된 media 검사를
  CI Gate에 연결한다. main/tag의 전체 matrix·Codecov·release packaging은 보존한다.

### 실제 검증

- 기능·점검 head `8fd0bdb`의 [전체 CI](https://github.com/hodadako/hikari/actions/runs/44905955885)와
  [CodeQL](https://github.com/hodadako/hikari/actions/runs/44905955971)은 성공했다.
  별도 15 진단 artifact는 실제 15.8.2 (24H232)에서 같은 0/0/60 temporal 정보,
  사본별 3회 EOF/decode 성공을 확인했다. 실제 Native Lock 적용·전환 검증은 아니다.
  26 ARM64는 프레임별 정보 검사 포함 4개 통과, Intel은 encoder 부재로 실제 인코딩
  1개 skip 및 나머지 3개 통과했다. 버전 준비 head와 태그 결과는 각각 별도 확인한다.
- 사용자 추가 설명에 따라 다른 OS는 예방 점검이며, 현재 사용 경험은 한 영상으로
  한정한다. 여러 영상·다른 OS에서 새로 재현됐다고 기록하지 않는다.
- 2026-11-21 후속 점검: 임시 legacy passthrough와 구형 Main10의 실제 temporal 정보는
  0/60프레임, 후보 temporal은 60/60이었다. 세 사본 모두 일반 decode/EOF 재읽기는
  3회 통과했다. box 이름에 더해 실제 sample attachment를 검사하도록 hardware 회귀를
  보강했고, Swift/Xcode 해당 4개 테스트를 각각 실패·skip 없이 통과했다.
  [별도 재현 도구·공통 스케줄 및 한계](NATIVE_LOCK_MEDIA_AUDIT_2026-11-21.md)를 기록한다.
  이 후속 점검은 제품 runtime 변경이나 macOS 15/26 실기기 잠금 검증을 포함하지 않는다.
- 현재 Mac: macOS 27.2.1 (26B131), Xcode 26.6 / SDK 26.5. 설치 앱 및 실제 wallpaper
  저장소를 변경하지 않았고, 실제 잠금·Apply/Restore·sudo/root 작업을 실행하지 않았다.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter AerialTemporalEncoderTests`:
  4개 통과, 실패·skip 없음. 임시 실제 HEVC encode의 temporal group·길이·decode와
  구형/손상/누락 파일 거부를 확인했다. active 교체 순서는 코드 검사이며 실기기 왕복 검증이 아니다.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --parallel`:
  135개 통과(exit 0), 기존 transaction/복원 fixture 포함.
- `xcodegen generate` 및 Debug `xcodebuild ... CODE_SIGNING_ALLOWED=NO build`: 통과.
- `xcodebuild ... CODE_SIGNING_ALLOWED=NO test`: 162개 통과, 실패·skip 없음. 실제
  26.6.2 재잠금 해결이나 물리 Intel 인코딩 성공을 뜻하지 않는다. CI 결과는 PR에서 별도 확인한다.
- 남은 승인된 26 실기기 검증: 같은 영상의 구형/후보 비교, 활성 사본의 temporal 정보,
  해제 후 1초 이내 재잠금 20회 및 3초 이상 간격 비교, reader/refresh 로그, 정상 데스크톱,
  백업 보존 및 Restore 왕복. 이번 버전/태그 배포 요청에는 로컬 앱 교체가 포함되지 않는다.

## Hikari v0.5.7 (28) — 설정 아이콘 선택 타일 간격 통일 (2026-11-15)

- 앱 아이콘은 `HStack(spacing: 16)`, 메뉴 막대 아이콘은 adaptive grid여서 설정 창 너비에
  따라 두 선택 영역의 아이콘 간 거리가 달랐다. preview 크기(64/58)와 제목 줄 제한도 달랐다.
- 두 영역을 같은 가로 배치와 공용 `IconPickerTile`로 맞춘다. 타일 폭 92pt, 타일 간격 16pt,
  preview 영역 64×64pt, 제목 두 줄 공간, padding 8과 선택 테두리를 공유한다.
  앱 preview의 fill과 메뉴 preview의 fit·58pt 렌더링을 유지한다.
- 실제 메뉴 막대 status item 크기, 아이콘 선택·파일 가져오기, General/About 구성과
  Native Lock은 변경하지 않는다. 사용자 요청으로 0.5.7 (28)·새 태그 v0.5.7로 배포 준비하며,
  기존 태그·asset, 최소 macOS 15.0, bundle identity와 Universal 배포를 유지한다.
  설치 앱·사용자 wallpaper 저장소는 변경하지 않는다.
- 기능 head 0a30041의 PR CI(43614557342)와 CodeQL(43614557307)이 통과했다.
  CodeRabbit의 actionable comment와 미해결 review thread는 없었다.
- 검증: XcodeGen 재생성 후 Debug build가 성공했다(`** BUILD SUCCEEDED **`).
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Hikari.xcodeproj -scheme Hikari -configuration Debug -destination 'generic/platform=macOS' -derivedDataPath /private/tmp/hikari-icon-picker-build CODE_SIGNING_ALLOWED=NO build`.
  `git diff --check`도 통과했다. 테스트는 추가하거나 실행하지 않았다. 실제 설정 화면의
  라이트/다크 모드·배율·긴 이름 표시 확인은 남아 있다.

- 0.5.7 metadata로 같은 Debug build를 다시 실행해 성공했다. 생성 앱 plist의
  0.5.7 (28)·최소 15.0과 앱/helper의 arm64·x86_64 및 각 최소 15.0을 확인했다.
  최종 PR 검사와 태그 CI·배포 ZIP 검증은 별도로 수행한다.

## Hikari v0.5.6 (27) — 영상 변환 상태와 라이브러리 관리 (2026-11-14)

- 사용자 요청으로 PR #81을 병합하고 0.5.6 (27) 및 새 태그 v0.5.6으로 배포 준비한다.
  기존 0.5.5 태그·asset을 유지하며 최소 macOS 15.0, bundle identity, Universal 앱/helper,
  portable ZIP·checksum 형식과 27 Native Lock 기본 활성화 정책을 유지한다.
- 기능 구현 head 38aca21의 PR CI(43595853311)와 CodeQL(43595853310)이 통과했다.
  CodeRabbit은 actionable comment가 없다고 보고했다. 실제 UI/취소 경로의 실기기 검증
  완료를 의미하지 않으며 아래 미검증 항목은 유지한다.
- 0.5.6 metadata로 XcodeGen 재생성 후 로컬 Release Universal build가 성공했다.
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Hikari.xcodeproj -scheme Hikari -configuration Release -destination 'generic/platform=macOS' -derivedDataPath /private/tmp/hikari-v056-release ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build`.
  실제 plist의 0.5.6 (27)·최소 15.0·bundle ID, 앱/helper 두 slice의 최소 15.0,
  두 앱 slice의 goldenGateNativeLockEnabled=true를 앱 실행 없이 확인했다.

- 사용자가 제안 중 2번(변환 진행률·취소)과 4번(즐겨찾기·제목 변경·검색)만 요청했다.
  General/About 구조 안에서 구현하며 Native Lock 켜기/끄기, 재생목록, 자동 전환은 추가하지 않는다.
- macOS 26/27 잠금 화면 파생 영상의 인코딩 timestamp로 진행률을 계산하고, writer 마무리·
  preview 생성·원자적 cache 게시까지 끝난 뒤 완료로 처리한다. UI 갱신은 초당 최대 5회다.
  detached worker와 VideoToolbox callback에도 취소 신호를 전달하며 생산·backpressure·
  writer 종료 대기에서 확인한다. 취소 시 작업 소유 임시 staging만 정리한다.
- 취소는 기존 transaction Restore가 아니다. 기존 데스크톱 재생·현재 잠금 화면을 유지하며
  명시적 재시도 전까지 해당 content ID의 준비·자동 적용을 억제한다. 취소 ID는 settings에
  저장해 재실행에도 유지한다. 변환을 끝내기 전 재시도는 새 worker를 만들지 않는다.
- 즐겨찾기는 settings의 ID 집합, 제목은 기존 contents.json의 title로 저장한다. 두 새 ID
  집합은 구형 settings에서 누락되면 빈 값으로 읽는다. 제목·즐겨찾기는 저장 성공 뒤 화면에
  반영하며 영상 경로·ID·선택·재생·Native Lock journal을 변경하지 않는다. 검색과 즐겨찾기
  필터는 view state이며 검색으로 숨긴 영상의 진행률·취소 UI도 별도로 유지한다.
- macOS 27.2.1 / Xcode 26.6·SDK 26.5에서 XcodeGen 재생성 후 Debug build가 통과했다.
  `git diff --check` 및 한국어·영어 문자열의 `plutil -lint`도 통과했다. 테스트는 추가하거나
  실행하지 않았다. 실제 취소·재시도·재실행·검색·제목 저장·VoiceOver·구형 settings 로드와
  macOS 15/26 런타임 회귀 확인은 남아 있다. 설치 앱·실제 wallpaper 저장소는 변경하지 않았다.
  위 결과는 기능 구현 당시 기록이며, 0.5.6 metadata 빌드 및 태그 CI는 별도로 확인한다.

## Hikari v0.5.5 (26) — 메뉴 팝오버·설정 화면 시각 정리 (2026-11-14)

- 사용자 요청으로 메뉴 막대 팝오버와 설정(Welcome·General·About)의 시각 정리를 0.5.5 (26)로
  릴리스 준비한다. 기능·정보 구조·Native Lock 동작은 바꾸지 않는다. 최소 배포 대상 15.0,
  bundle identity, 기존 태그/asset을 유지한다.
- 이슈와 영향: 간격 값이 4px 단위에서 벗어나 있었고(14·22·6·3·10), 팝오버 행 아이콘이 채움·
  외곽선으로 섞여 폭이 달라 레이블이 한 열에 맞지 않았다. 팝오버 행에는 hover 표시가 없었다.
  Safety Status·macOS major 업데이트 전 Restore 경고·About의 업데이트 차단 사유는 본문 글자를
  주황/초록으로 칠해 라이트 모드 대비가 낮았다. About 소개 문구는 코드 키
  (`Native live wallpaper for macOS.`)와 문자열 파일 키(`Live wallpaper for macOS.`)가 달라
  한국어에서도 영어로 표시됐다.
- 조치: 간격을 4/8/12/16/24로 맞췄다. 팝오버 행은 공용 `MenuRowLabelStyle`(16pt 아이콘 열,
  최소 높이 28)과 `MenuRowHover`(primary 8% 정적 표면, 반경 6, 애니메이션 없음)를 쓴다.
  빈 상태 아이콘을 `sparkles.tv`에서 `film`으로 바꾸고 썸네일과 같은 72×44 상자에 둔다.
  주황·초록은 아이콘에만 남기고 글자는 primary/secondary로 표시한다. 경고 문구와 표시
  조건은 그대로다. 제목 굵기를 semibold로 낮추고, 컴팩트 키캡 글자를 9pt에서 11pt로
  올리고, 라이브러리의 해상도·길이에 고정폭 숫자를 적용했다. 아이콘 선택 타일은 padding 8,
  반경 20으로 통일했다.
- 문구: `Bring your desktop to life` → `No video yet`, 한 줄 캡션 세 개의 마침표 제거,
  About 소개 문구 키를 코드와 일치시켜 한국어 번역이 표시되게 했다. 영어·한국어를 함께
  갱신했다. README의 태그라인은 유지한다.
- 유지한 제약: `ThumbnailView`의 aspect-fit·frame→clip→compositing 순서와 72×44pt/160px
  decode, 상태 항목 아이콘 크기와 정적 반짝임, General/About 두 탭, 설정 창 닫기 시 hosting
  controller 해제, 최상위 오류 alert, 업데이트 버튼의 enabled 조건은 변경하지 않았다.
- 검증: macOS 27.2.1 / Xcode 26.6·SDK 26.5에서 0.5.5 metadata로 XcodeGen 재생성 후
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Hikari.xcodeproj -scheme Hikari -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test`
  가 성공했다(`** TEST SUCCEEDED **`). Debug 앱 plist에서 0.5.5 (26)를 확인했다. 두 문자열
  파일의 `plutil -lint`가 통과했다.
- 남은 제약: 앱을 설치·실행해 화면을 확인하지 않았다. 팝오버 행 정렬과 hover, 특히 `Menu`인
  `Change Content` 행의 레이블 스타일 적용, 다크 모드·배율·VoiceOver, macOS 15/26/27 각각의
  렌더링은 수동 확인이 필요하다. 빌드·테스트 성공을 이 시각 확인으로 해석하지 않는다.

## Hikari v0.5.4 (25) — 앱 업데이트 직전 Native Lock 자동 복원 (2026-11-14)

- 사용자 요청에 따라 PR #79의 자동 복원 변경을 0.5.4 (25)로 릴리스 준비한다.
  기존 0.5.3 이하 앱에는 자동 복원이 없으므로 처음 0.5.4를 설치할 때는 수동 Restore가
  필요하다. 자동 복원은 0.5.4에서 이후 버전으로 업데이트할 때 동작한다.
  최소 배포 대상 15.0, bundle identity, Universal 배포 및 기존 태그/asset을 유지한다.
- 0.5.4 metadata로 XcodeGen 재생성 후 Release Universal build가 성공했다.
  실제 앱 plist에서 0.5.4 (25)·minimum 15.0·기존 bundle ID를 확인했고, 앱과 helper의
  arm64/x86_64 slice 및 각 minimum 15.0을 확인했다. 앱 실행 없이 두 slice의
  goldenGateNativeLockEnabled 저장 값이 true임을 확인했다. 이 검사는 실기기 잠금 화면
  또는 자동 Restore→업데이트 흐름의 성공을 뜻하지 않는다.

- 0.5.1 로컬 앱은 Native Lock이 active인 동안 About의 업데이트 버튼을 비활성화했다.
  화면의 Restore 안내와 `AppModel.updateBlockedReason`을 대조해 기존 안전 정책에 따른
  차단임을 확인했다. 사용자는 업데이트 시 자동 복원을 요청했다.
- 업데이트 준비 차단과 최종 앱 교체 차단을 분리한다. 새 앱 다운로드·checksum·bundle·
  signature·설치 경로 검증 뒤 기존 Restore 엔진을 호출하고, 성공 및 최종 journal 검사를
  통과한 경우에만 helper를 실행한다. 실패·취소 시 기존 앱을 유지하고 오류를 표시한다.
- 업데이트 중 Native Lock 자동 적용·유지보수·renderer refresh를 중단하고, 진행 중 작업과
  잠금/잠자기 상태에서는 복원을 시작하지 않는다. 미지원 기록·백업 손상·migration 실패는
  계속 차단한다. macOS 15 관리자 승인은 우회하지 않는다. 한국어·영어 안내를 추가했다.
- macOS 27.2.1 / Xcode 26.6·SDK 26.5에서 다음 Debug build가 성공했다:
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Hikari.xcodeproj -scheme Hikari -configuration Debug -derivedDataPath /private/tmp/hikari-auto-restore-build CODE_SIGNING_ALLOWED=NO build`.
  기본 `xcode-select`는 CommandLineTools를 가리켜 첫 시도는 시작하지 못했고, 전역 설정을
  바꾸지 않고 명령 범위의 `DEVELOPER_DIR`로 해결했다. 기존 AVFoundation deprecated API와
  Sendable 경고는 남아 있다. 이 변경에서 테스트를 추가·실행하지 않았다.
- 실제 updater의 자동 Restore→앱 교체, macOS 15 승인 취소, 다운로드 중 잠금 및 실패 후
  재시도 실기기 검증은 미실행이다. 현재 로컬 앱과 실제 wallpaper 저장소를 변경하지 않았다.
  아래 기록은 PR 최초 구현 시점의 결과다. 버전 metadata와 태그 CI 결과는 별도로 남긴다.

## Hikari v0.5.3 (24) — macOS 27 Native Lock 활성화

- 사용자가 비활성화된 0.5.2 대신 활성화된 버전 게시를 명시적으로 요청했다.
  기존 태그·asset은 유지하고 0.5.3 (24)에서 userAerials27 backend를 기본 활성화한다.
- 제품 flag를 goldenGateNativeLockEnabled로 명명해 활성화를 실기기 검증 완료로
  표현하지 않는다. 15/26 backend, schema/index 검사, 백업·hash·journal·소유권·
  OS provenance, 선택적 Restore와 updater의 미완료 transaction 차단은 유지한다.
- 27.2.1 한 대의 실제 Apply/Restore·파일 접근은 이전 조사에서 확인했으나, 마지막
  타이밍 수정 뒤 반복 잠금의 검은 화면 해소는 아직 미확인이다. 재부팅·외부 화면·Spaces
  검증도 남아 있다. 사용자 요청에 따른 활성화가 완전 호환 확인을 의미하지 않는다.
- 기본 정책과 SafetyInspector가 주입 없이 27 backend를 선택하는지, 잘못된 schema·
  index는 계속 거부하는지 임시 fixture 회귀 테스트를 추가한다. 실제 wallpaper 저장소는
  이번 버전 변경·테스트 과정에서 수정하지 않았다.
- macOS 27.2.1 / Xcode 26.6·SDK 26.5에서 `swift test --parallel` 134개와
  `xcodebuild ... CODE_SIGNING_ALLOWED=NO test` 161개가 통과했다(실패·skip 0).
  기본 활성화 정책, schema/index 거부, 기존 Apply/Restore·rollback·복구 fixture를
  포함한다. 실제 잠금 화면 재생 결과로 해석하지 않는다.

## Hikari v0.5.2 (23) — 2026-11-14 게시

- [v0.5.2](https://github.com/hodadako/hikari/releases/tag/v0.5.2)를 게시했다.
  [태그 전체 CI](https://github.com/hodadako/hikari/actions/runs/43566802783)는 macOS 15/26
  ARM64·Intel 및 xcode-27, coverage·패키징을 통과했다. 배포 ZIP의 checksum·서명·
  0.5.2 (23)·Universal/minimum 15.0을 확인했다. 이 버전의 27 Native Lock은 비활성이다.

### 게시 전 준비 기록

- 사용자 요청에 따라 PR #75·#76의 변경을 포함하는 다음 릴리스 버전을 0.5.2로
  지정했다. build number는 23으로 기존 0.5.1 (22) 로컬 검증 앱과 구분한다.
  최소 macOS 15.0, bundle identifier, Universal·ZIP/checksum 형식은 유지한다.
- PR #76 최종 커밋 b0a002a의 macOS 15/26 ARM64·Intel 및 xcode-27 전체 CI와
  CodeQL이 통과했다. 이는 마지막 타이밍 수정 뒤 실제 잠금 화면 재생 확인을
  대신하지 않는다. 사용자 반복 잠금 결과 확인 전 production 27 gate는 false이며
  v0.5.2 태그와 GitHub Release는 게시하지 않았다.
- 0.5.2 Release Universal 빌드가 성공했다. 생성 앱 Info.plist에서 0.5.2 (23),
  minimum 15.0, 기존 bundle identifier를 확인했다. 구현 변경 없이 버전 metadata만
  바꾼 작업이며 테스트를 새로 실행하지 않았다. 현재 Mac의 활성 transaction을
  보존하기 위해 gate가 꺼진 릴리스 준비 빌드로 로컬 검증 앱을 교체하지 않는다.

### 0.5.1 (22) 후보 조사 및 검증 기록

- 계층 인코딩 적용 뒤에도 단축키 잠금에서 검은 화면이 재보고됐다. 14:01:24.162
  unlock 뒤 14:01:24.814 refresh로 기존 2초 대기를 우회한 실제 로그를 확인했다.
  재잠금 시 이전 timer를 취소하고, 마지막 unlock의 monotonic deadline을 주기
  유지보수와 timer가 공유하게 했다. 프로세스 제어 직전 세션 잠금도 다시 확인한다.
  인코딩 수정만으로 해결됐다고 기록하지 않으며 실제 반복 잠금 재검증이 필요하다.
  로컬 Swift 132개·Xcode 159개가 실패/skip 없이 통과했다. 최초 샌드박스 Xcode 실행은
  testmanagerd 연결 차단으로 실패했고 일반 실행 권한 재시도 결과와 구분한다.

- 후속 검은 화면 조사: 사용자는 잠금 화면이 계속 검고 재잠금해야 회복된다고 보고했다.
  실제 sample-reader Code=4와 활성 Main10 파일의 tscl/tsas 누락을 확인했다. 27 전용
  공개 VideoToolbox 계층 인코딩, 실제 MOV 그룹 검증, 독립 cache version을 추가했다.
  기존 schema 2 transaction의 실제 Restore로 두 catalog 설정·원본 bytes 복구를 확인한 뒤
  같은 영상을 새 형식으로 적용했다. 반복 잠금 확인 전 release gate는 계속 false다.
  최종 로컬 Swift 128개·Xcode 151개가 통과했고 Universal/minimum 15.0·서명을 검증했다.
  [근거와 검증 범위](NATIVE_LOCK_BLACK_SCREEN.md)를 참고한다.

- 2026-11-14 추가 리뷰: 원본 Linked가 없는 macOS 26 bootstrap 기록의 선택 Restore가
  남은 소유 choice 때문에 중단되는 경로를 수정했다. 원본 값이 없는 소유 Linked만 제거하고
  현재 topology·외부 선택·원본 Desktop/Idle를 보존하는 fixture를 추가했다.
  Hikari 적용 전에 Apple seed만 materialize하고 중단된 기록은 별도로 차단한다.
  이 seed를 소유 asset으로 간주하거나 27에서 이전 Index 전체를 replay하지 않는다.
  원래 OS의 검증된 materialized hash 복원은 유지한다.

- 27.2.1의 실제 사용자 Aerial 저장소와 기존 transaction 백업을 읽기 전용으로
  조사했다. schema/provider/Linked/configuration/placement를 검사하는 별도 preflight와
  익명화 fixture를 추가했다. [조사와 검증 계획](NATIVE_LOCK_MACOS27.md)을 참고한다.
- 새 journal에 생성 OS를 기록한다. 26 기록은 27의 자동 적용·유지보수가 인계하지
  않는다. 명시적 upgrade Restore는 원본·현재 구조와 두 backup hash를 먼저 검사하고,
  현재 topology에 소유 Linked choice만 병합한다. 이전 OS 전체 snapshot은 덮어쓰지 않는다.
- Restore 전 원본 index/manifest를 모두 사전 검증하고 공유 파일의 입력 hash를 재확인한다.
  macOS 15 root 경로, macOS 26 초기화, 사용자 데이터 및 기존 backup 보존 규칙을 유지한다.
- `xcode-27` fixture 검증·xcresult 보관·release coverage를 보강한다. 기존 네 runner와
  checksum/Universal/minimum 15.0 배포 검사는 유지한다. 버전은 0.5.1 (22) 후보다.
- 로컬 SwiftPM 106개와 Xcode 126개 테스트, Debug Universal build가 통과했다.
  추가 SwiftPM 경계 테스트 3개는 별도로 통과했다. 최초 후보의
  [전체 CI](https://github.com/hodadako/hikari/actions/runs/43347393969)는 macOS 15/26
  ARM64·Intel 및 27 빌드·테스트를 통과했고,
  [CodeQL](https://github.com/hodadako/hikari/actions/runs/43347377809)도 성공했다. 초기 읽기 전용 단계에서는 실제 Apply/Restore·agent restart·잠금/해제·재부팅을
  수행하지 않았다. 아래 승인된 실기기 검증과 구분한다. production gate는 false이며
  fixture에서 후보 capability를 주입한다. 잠금 화면 재생 확인 전 지원 완료로
  릴리스하지 않는다.
- 이후 사용자가 현재 Mac의 실제 Apply/Restore 검증을 명시적으로 승인했다. 앱·Hikari
  128개 파일·사용자 wallpaper store 245개 파일을 백업하고 hash를 검증했다.
  0.5.1 (22) 검증용 빌드의 최초 실행은 기존 파일을 변경하지 않았다.
- 기존 26 기록의 선택적 Restore와 새 27 기록의 Apply → 30초 54/54 Linked 유지 →
  Restore가 성공했다. manifest는 원본 bytes로 복원됐고 Index는 LastSet/LastUse
  timestamp 108개만 달랐다. 외부 asset과 54개 topology 경로, 원본 백업을 보존했다.
  현재 영상을 재적용해 두 번째 안정화도 통과했다. 설정·콘텐츠·아이콘·미디어·기존
  backup과 root catalog hash는 유지됐다. sudo/root 작업은 수행하지 않았다.
- **실제 잠금 화면 검증은 실패했다.** 사용자는 기본 화면이 그대로라고 확인했다.
  30초 Index 유지 결과를 실제 재생 성공으로 해석하지 않는다. 렌더러는 stale schema 1
  사용자 catalog 대신 schema 2 fallback을 읽고 Golden Gate.mov를 열었다. 실패 기록을
  보관하고 마지막 trial transaction을 Restore했으며 gated 후보로 되돌렸다.
- 27 전용 userAerials27 backend는 bundled schema 2를 별도 사용자 catalog로 복사하고,
  catalog 선택 설정 두 개를 원본·hash와 함께 journal에 보관한다. 외부 override는 차단하며
  Restore는 소유 설정만 되돌린다. 26의 공유 schema 1 파일과 15 root 경로는 유지한다.
- CodeRabbit 지적을 반영해 maintenance 전에 소유 asset이 남아 있는지 검사하고,
  사진 또는 Linked 없는 외부 선택을 유지한 채 Restore할 수 있도록 분리했다.
- 새 schema 2 경로의 SwiftPM 123개, 로컬 Xcode 146개 테스트가 통과했다. 실제 재시도 전
  앱·설정·wallpaper 파일과 Aerial 설정을 다시 백업했고 388개 파일 hash를 검증했다.
  재부팅·다중 디스플레이·교체·반복 잠금 및 새 catalog 설정 복원 실기기 확인은 남아 있다.
  production gate는 false이고 0.5.1 tag/Release는 만들지 않았다.
- 보완한 검증 빌드가 새 schema 2 override를 읽고 실제 Hikari 영상 파일을 여는 것을
  renderer 로그와 lsof로 확인했다. 54/54 선택, 원본 Apple asset 164개 보존, activation
  backup hash, 공유 schema 1·root catalog 무변경을 확인했다. 현재 사용자 반복 잠금 확인을
  기다리며 활성 상태로 두었다. 실제 움직이는 재생 성공과 catalog 설정 Restore 성공은
  아직 선언하지 않는다.

<a id="unreleased--macos-27-golden-gate"></a>

## Hikari v0.5.0 (21) — macOS 27 Golden Gate (2026-11-13)

### 릴리스 범위

- PR #73의 macOS 27 지원 정책과 복구 보호를 포함한다. `MARKETING_VERSION`은
  `0.5.0`, `CURRENT_PROJECT_VERSION`은 `21`이며 최소 macOS는 `15.0`이다.
- macOS 15/26은 기존 Native Lock backend를 사용하고 macOS 27은 데스크톱 영상을
  제공한다. macOS 27의 Native Lock 적용·유지보수·Restore는 차단하며 기존 기록과
  백업은 보존한다. 미완료 기록이 있으면 앱 내 업데이트 설치가 차단된다.
- 배포 파일은 `Hikari-macOS-portable.zip`과 `.sha256`이며 ARM64·Intel universal,
  ad-hoc 서명·비공증 형태다.
- 이 릴리스에 포함된 PR #73 소스는 로컬 SwiftPM 90개, Xcode 113개 테스트와
  macOS 15/26 ARM64·Intel 및 Xcode 27 CI를 통과했다. 릴리스 버전의 태그 CI,
  패키지 checksum·서명과 실제 설치 검증은 게시 과정에서 확인한다.


### Apple 공식 자료

- macOS 27의 AppKit/SwiftUI 메뉴 이미지 기본값과 파일 패널 동작이 SDK에 따라
  달라진다. Hikari 상태 항목은 `NSStatusItem`과 `NSPopover`를 사용하며 영상·아이콘
  패널은 이미 파일 형식과 디렉터리 선택 여부를 지정한다. Settings의 General/About,
  다크 모드, 배율, VoiceOver는 실제 UI에서 확인해야 한다.
  [macOS 27 Release Notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)
- Apple은 전체 화면에서 Mission Control을 오갈 때 Dock이 남거나 창이 사라지는
  문제를 수정했다. 27.2 노트에는 외부 디스플레이 연결 때 배열이 바뀔 수 있는 문제가
  기재돼 있다. Hikari의 desktop window level, all-Spaces membership, display ID diff,
  공유 `AVQueuePlayer`와 ready layer 교체에는 해당 노트에서 변경할 계약을 확인하지
  못했다. 같은 노트의 알림 프롬프트 이슈가 Hikari에 재현되는지는 미확인이다.
  [macOS 27 Release Notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes),
  [macOS 27.2 Release Notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_2-release-notes),
  [AVPlayerLooper](https://developer.apple.com/documentation/avfoundation/avplayerlooper)
- Apple은 타 개발 팀 앱 컨테이너에 대한 접근 프롬프트를 없애고 기본 거부하며,
  로컬 TCC DB에 대한 직접 접근도 차단한다. XProtect에 의한 추가 제한이 가능하다.
  Hikari는 알림에 UserNotifications, 로그인 항목에 ServiceManagement를 사용한다.
  Aerial 경로에 위 정책이 어떻게 적용되는지는 별도 검증 사항이다. 공개 노트에서
  Aerial manifest·Linked 선택·Lock Screen·Screen Saver 전환의 쓰기 계약이나
  새 renderer 재시작 순서는 확인할 수 없었다.
  [macOS 27 Release Notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)
- Xcode 27은 Apple Silicon에서 실행되며 macOS 12 이상으로 Universal 빌드를
  배포할 수 있다. 배포 대상을 macOS 27로 올리면 기본 아키텍처에서 x86_64가
  빠진다. Hikari는 macOS 15.0을 유지한다. macOS 27 자체는 Apple Silicon Mac에서
  지원된다.
  [Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes),
  [Apple 지원 기종](https://support.apple.com/en-us/127455)

### 읽기 전용 실기기 관찰과 외부 사례

- Apple Silicon macOS 27.2.1 (26B131)에서 사용자 소유
  `~/Library/Application Support/com.apple.wallpaper/aerials/manifest/entries.json`을
  읽었다. schema 1과 `assets`·`categories` 배열, 기존 이름의 URL·preview·
  대표 asset 필드가 있었다. 사용자 소유 `videos/`·`thumbnails/`에 0600과
  0644 파일이 있었고 manifest는 0644였다. `Store/Index.plist`의
  `AllSpacesAndDisplays`, `Displays`, `Spaces`, `SystemDefault`와
  `Linked.Content` 아래 바이너리 `EncodedOptionValues`도 읽었다.
- root 소유 idleassets manifest와 `WallpaperAgent.app`,
  `WallpaperAerialsExtension.appex` 번들의 존재를 확인했다. 설치된 파일과
  POSIX 권한은 Hikari 프로세스의 TCC 승인, 적용 시 에이전트 순서, 파일 접근,
  매핑 유지 또는 다음 잠금의 재생을 입증하지 않는다. 실제 저장소 쓰기, 에이전트
  신호 전송 및 관리자 작업 없이 조사했다.
- 이 Mac에 남아 있던 `userAerials` 활성 기록을 읽었고 Index와 manifest 원본
  백업이 각각 journal hash와 일치했다. 현재 Index의 hash는 적용 시점과 달랐지만,
  확인한 46개 Linked choice는 모두 기록의 asset을 가리켰다. 실제 잠금 표시와
  시스템 파일을 쓰는 복원은 시험하지 않았다.
- Phosphene은 private `WallpaperExtensionKit` provider를 macOS 27 베타에서
  테스트했다고 기록했다. 해당 경로는 Hikari의 사용자 Aerial transaction과
  다르므로 실제 교체·재부팅·복원 결과의 근거로 사용하지 않았다.
  [Phosphene 프로젝트 기록](https://github.com/muqiralabs/phosphene-livewallpaper)

### 구현과 검증

- `NativeLockOperatingSystemPolicy`는 OS별로 검토한 backend를 고른다. 현재
  저장소 검증은 별도로 수행한다. macOS 27에서는 Apply, Restore, 선택 자동
  적용, launch/unlock refresh와 주기 reconciliation을 차단한다. 미완료 기록과
  백업을 보존하고 General에 표시하며, 앱 업데이트 설치를 차단한다. 읽을 수 없는
  active marker도 사용자에게 알리고 업데이트를 차단한다. 저장된 기록이 있으면
  라이브러리가 비어 있어도 General의 상태를 볼 수 있다.
- Restore의 호환성 확인은 journal phase 변경, 에이전트 제어 및 Index 교체
  전에 한다. macOS 26과 15에 각각 일치하는 기록은 기존 hash 검증과 복원
  경로를 사용한다. macOS 26은 Apply/Restore에서 알 수 없는 manifest schema를
  거부한다. 기존 사용자의 라이브러리, 설정, Bundle Identifier 및 업데이트
  archive 형식은 같은 저장 규칙을 사용한다.
- CodeRabbit 리뷰 후 일시적인 transaction 읽기 오류는 영상 선택·가져오기에서 다시
  읽고 상태를 갱신한다. 복구된 활성 기록은 지원되는 backend에서 유지보수를 다시
  시작한다. `main`의 CI 정책 문구도 실제 macOS 15/26 네 runner 구성에 맞췄다.
  설정의 작업 오류 알림을 공통 부모로 옮겨 General에서도 가져오기·Restore 실패를
  표시한다. 초기 설정과 기존 오류 메시지·해제 방식은 같은 바인딩을 사용한다.
- Xcode 27에서 알림 delegate의 foreground callback이 비격리 프로토콜 요구 사항과
  맞지 않는다는 진단을 확인했다. 앱 상태를 읽지 않는 이 callback을 비격리로 선언했다.
  알림 클릭에서 UI를 여는 동작은 MainActor를 사용한다. Aerial 인코더의 macOS 13
  deprecation 및 Sendable 경고는 남아 있으며 SDK 27에서도 빌드된다.
- 로컬 macOS 27.2.1에서 Xcode 26.6과 SDK 26.5로 `swift test` 90개 통과.
  `xcodebuild build` 성공, `xcodebuild test` 113개 통과. Xcode 테스트에는
  WindowServer 창의 ready frame, wake/Space 복구와 공유 player·Pause 보존, 업데이트
  확인과 알림 routing이 포함된다. `lipo`와 `vtool`로 앱과 helper의 ARM64·x86_64
  및 각 slice의 `minos 15.0`을 확인했다. fixture는 활성 macOS 26 기록을 다시
  읽고 macOS 27 Apply/Restore 거부 후 marker, journal, 원본 백업, Index,
  manifest와 media bytes를 확인한 뒤 macOS 26 경로에서 복원한다. 잘못된 schema와
  staged media hash 실패, 기존 저장소 마이그레이션도 검증한다.
- GitHub의 정식 `xcode-27` ARM64 job은 macOS 27/SDK 27을 확인하고 Universal
  앱과 helper를 빌드한 뒤 SwiftPM/Xcode 테스트를 실행한다. 기존 macOS 15/26
  ARM64·Intel 빌드/테스트, release packaging·checksum과 Codecov 검사는 유지한다.
  [GitHub 정식 제공 공지](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/)

### 실기기에 남은 검증

- 다중 물리 디스플레이에서 Mission Control·Spaces·전체 화면, 모니터 연결·해제와
  주 화면 변경, 장시간 sleep/wake, lock/unlock을 직접 반복한다. 메뉴 막대·Dock·
  바탕화면 아이콘 계층, 첫 프레임, 깜빡임, 재생 위치·Pause·음소거를 확인한다.
- 메뉴 막대 팝오버와 설정 닫기/재활성화, 파일·아이콘 선택, 알림 프롬프트와 클릭
  이동, 로그인 실행, 다크 모드·배율·VoiceOver 및 실제 업데이트 설치를 확인한다.
  SDK 27로 빌드한 동일 앱의 macOS 15/26 실사용도 별도 확인한다.
- macOS 27 Native Lock을 활성화하기 전에 별도 승인된 환경에서 최초 적용, 교체,
  실패, 재부팅, 연속 잠금 및 복원으로 lifecycle과 접근 권한을 검증해야 한다.
  이미 업그레이드한 기록은 현재 OS에서 읽기만 가능하다. 복원에는 원래 OS와
  일치하는 wallpaper store가 필요하다.

## Hikari v0.4.0 (20) — Native Lock 및 업데이트 알림 (2026-10-30)

### 이슈와 영향

- Issue #69에서 처음 고른 영상의 macOS 26 잠금 화면용 변환이 시작될 때 진행 알림이 없고, 변환 완료 때만 알림이 왔다. 사용자는 변환 중인지 기다려야 하는지 알기 어려웠다.
- 새 앱 버전이 생겼을 때도 알림을 유지해야 했다. 자동 업데이트 확인과 새 버전별 알림은 이미 구현돼 있었으므로 이를 함께 회귀 검사한다.

### 조치

- `UpdateNotificationService`를 `AppNotificationService`로 통합해 업데이트 가능, 잠금 화면 영상 변환 시작, 변환 완료 알림의 권한 확인·생성·게시를 한 곳에서 처리한다.
- macOS 26에서 준비 작업을 시작할 때 영상 제목이 포함된 알림을 보내고, Aerial용 변환·preview 준비가 끝나면 별도 알림을 보낸다. 두 알림은 같은 알림 스레드에 묶고 서로 다른 식별자를 사용해 시작 알림이 완료 알림에 의해 대체되지 않게 한다.
- 준비 알림을 클릭하면 General 설정을 열고, 업데이트 알림을 클릭하면 About의 업데이트 항목을 연다. 새 버전별 자동 알림 동작은 유지한다.
- 시작 알림의 영어·한국어 문구를 추가했다. `MARKETING_VERSION`을 `0.4.0`, `CURRENT_PROJECT_VERSION`을 `20`으로 올렸다.
- 릴리스 점검 guardrail의 화면 보호기 갱신 문구가 현재 Hikari target과 다름을 확인했다. Hikari는 `.saver`를 설치·갱신하지 않으며 legacy 구현은 `Archive/HikariLegacy`에만 남아 있으므로, 현재 앱 업데이트 흐름을 확인하도록 문구를 갱신했다.

### 검증

- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodegen generate`가 통과했다.
- Hikari scheme의 전체 Xcode XCTest가 로컬 ARM64 환경에서 통과했다. 새 테스트는 준비 시작/완료 알림 내용·분리된 식별자·General 경로, 업데이트 버전 알림·About 경로를 확인한다. 기존 monitor 테스트는 새 버전만 자동 알림을 내고 중복·오프라인 알림을 억제하는 동작을 확인한다.
- Release 구성의 Xcode build가 통과했다. bundle plist는 `0.4.0 (20)`, `com.hodadako.Hikari.NativeLocal`이고 앱과 `hikari-native-tool` 실행 파일은 둘 다 x86_64/arm64 universal이며 테스트 PlugIns는 포함하지 않는다.
- PR #70은 `df6a643f`로 병합됐다. [PR CI](https://github.com/hodadako/hikari/actions/runs/40982484507)와 [PR CodeQL](https://github.com/hodadako/hikari/actions/runs/40982484649)이 통과했다. [main CI](https://github.com/hodadako/hikari/actions/runs/40983933157)는 macOS 15/26 ARM64·Intel 네 환경의 빌드·테스트와 CI Gate를 통과했고, [main CodeQL](https://github.com/hodadako/hikari/actions/runs/40983933169)의 Actions·Swift 분석도 통과했다.
- [v0.4.0 태그 CI](https://github.com/hodadako/hikari/actions/runs/40986894304)는 네 환경의 빌드·테스트·coverage와 macOS 15 패키징, CI Gate를 통과했다. [GitHub Release](https://github.com/hodadako/hikari/releases/tag/v0.4.0)는 2026-10-30에 게시됐고 macOS 15/26, universal x86_64/arm64, ad-hoc 서명 및 비공증 상태를 release notes에 명시했다.
- 공개한 [portable ZIP](https://github.com/hodadako/hikari/releases/download/v0.4.0/Hikari-macOS-portable.zip)의 SHA-256은 `66b59aa7ebd00eb7424aa6f11bf01af29da1eb0cfe3b9742706c5ac7321c0ba3`이며, 제공된 [.sha256 파일](https://github.com/hodadako/hikari/releases/download/v0.4.0/Hikari-macOS-portable.zip.sha256) 및 GitHub asset digest와 일치한다. 압축 해제본은 `codesign --verify --deep --strict`를 통과했고 `Signature=adhoc`였다. plist는 `0.4.0 (20)`, bundle ID `com.hodadako.Hikari.NativeLocal`, 최소 macOS `15.0`이며 앱과 `hikari-native-tool` 실행 파일 모두 `x86_64 arm64` universal이다.

### 남은 제약

- 실제 알림 권한 선택과 macOS 배너 표시·클릭은 OS 알림 센터 동작이므로 수동 확인이 남아 있다. 준비 실패 때는 기존 오류 표시가 유지되고 준비 완료 알림은 보내지 않는다.
- 배포 asset은 기존 정책대로 macOS 15/26 지원 범위의 universal x86_64/arm64 앱이며 ad-hoc 서명·비공증 상태다.

## Hikari v0.3.9 (19) — README 빠른 설치 안내 (2026-10-22)

### 이슈와 영향

- 처음 방문한 사용자가 AI agent에 바로 붙여 넣을 설치·초기 설정 안내를 README에서 빠르게 찾기 어려웠다. 한국어 README의 badge 정렬도 영어판과 일치하지 않았다.

### 조치

- PR #61에서 영어·한국어 README 최상단에 복사해 바로 사용할 수 있는 Fast Install 안내를 추가했다. macOS 26에서 영상 선택이 Native Lock Screen에도 적용된다는 점을 설명하고, 영상을 고르기 전에 사용자 승인을 받도록 안내한다. 중복 안내는 제거하고 한국어 badge를 가운데 정렬했다.
- `project.yml`을 `MARKETING_VERSION: 0.3.9`, `CURRENT_PROJECT_VERSION: 19`로 올렸다.
- main push CI matrix를 `CHANGE_GUARDRAILS.md`에 적힌 macOS 15/26 ARM64·Intel 네 runner 검증에 맞췄다. PR은 기존 macOS 15 대표 runner를 사용하고 정상 release tag는 네 runner 전체를 사용한다.
- PR #65에서 `WallpaperControllerTests.preparePlayback()`의 테스트 전용 영상 준비 대기를 5초에서 15초로 늘리고, timeout 진단을 추가했다. 제품 동작은 바꾸지 않았다.

### 검증

- PR #61은 `b091097`로 main에 병합됐다. 필수 PR 체크와 CI Gate가 통과했고, docs-only 변경에서 생략된 Swift CodeQL 분석을 Actions 분석과 함께 브랜치에서 추가 실행해 둘 다 성공했다.
- PR #65의 macOS 15 CI, Actions·Swift CodeQL이 통과했고, PR은 `9715c3d`로 병합됐다. 병합 main CI [`39652173654`](https://github.com/hodadako/hikari/actions/runs/39652173654)는 macOS 15/26 ARM64·Intel 네 runner의 빌드, 테스트, coverage와 CI Gate가 모두 통과했다. main CodeQL [`39652173652`](https://github.com/hodadako/hikari/actions/runs/39652173652)의 Actions·Swift 분석도 통과했다.
- v0.3.9 tag CI [`39654717415`](https://github.com/hodadako/hikari/actions/runs/39654717415)는 macOS 15/26 ARM64·Intel 네 runner의 빌드·테스트·coverage·패키징과 CI Gate를 모두 통과했다. GitHub Release [`v0.3.9`](https://github.com/hodadako/hikari/releases/tag/v0.3.9)는 2026-10-21 18:47 UTC에 게시됐고 최신 release로 표시된다. Release notes에는 macOS 15/26 지원, universal x86_64/arm64, ad-hoc 서명 및 notarization 미적용을 명시했다.
- `Hikari-macOS-portable.zip`을 내려받아 제공된 `.sha256`과 대조했다. ZIP SHA-256은 `4c895b7b96451e13d79ec85b5b85ba9983794a343786c6d54ca02b3baecb9a5d`이며, GitHub asset digest와도 일치한다. 압축 해제본은 `codesign --verify --deep --strict`를 통과했고 `Signature=adhoc`였다. `CFBundleShortVersionString`은 `0.3.9`, `CFBundleVersion`은 `19`, bundle ID는 `com.hodadako.Hikari.NativeLocal`, 이름과 실행 파일은 `Hikari`다. 앱 실행 파일, native helper, 두 framework 모두 `x86_64 arm64`를 포함한다.

## Hikari v0.3.8 (18) — 업데이트 안내와 잠자기 복귀 복구 (2026-10-21)

### 이슈와 영향

- v0.3.5에서는 잠자기 복귀 뒤 재생 queue의 항목이 사라지면 선택한 영상이 검은 화면으로
  남을 수 있었다. 건강한 queue와 표시 surface를 보존하면서 고장 난 재생만 복구해야 했다.
- 새 버전을 About에서 직접 확인해야 했고, 새 릴리스가 있어도 사용자가 놓칠 수 있었다.

### 조치

- 잠자기 복귀 뒤 current item·looper 상태를 확인하고 선택 영상의 queue를 공유 player 안에서
  다시 준비한다. 표시 surface는 topology 안정화 뒤 복구하며, Pause·음소거 의도와 기존 창을
  유지한다. 초기 비동기 queue에는 5초 준비 유예를 둔다.
- 새 릴리스를 24시간 간격으로 자동 확인하고, 설치 가능한 ZIP과 checksum이 함께 있는
  버전만 메뉴와 macOS 알림으로 안내한다. 마지막 유효 결과를 저장하며 수동 확인은 주기를
  우회한다. 미완료 Native Lock transaction 또는 storage migration 오류가 있으면 실제
  업데이트 설치는 계속 차단한다.
- 메뉴의 업데이트 항목과 알림은 About으로 이동한다. 사용자에게 붙여넣기용 설치·초기 설정
  안내를 README에 추가했다.

### 검증

- 업데이트 기능 추가 후 전체 Xcode 테스트 100개, 보완 후 업데이트 테스트 11개가 실패 없이
  통과했다. wake 복구의 5초 대기를 반영해 통합 테스트 제한 시간을 15초로 늘린 PR #62는
  macOS 15 CI와 CodeQL(actions·Swift)을 통과했다. main의 v0.3.6 준비 커밋도 macOS 15
  ARM64/Intel CI를 통과했다.
- v0.3.6 태그 CI (#39518907106)는 `macos-26` ARM64와 Intel에서
  `testWakeRecoveryRepopulatesEmptyQueueOnSamePlayerAndWindows`가 실패했다. 테스트 helper가
  `currentItem`을 기다리지 않아 복구 전 상태에서 반환한 문제였다. PR #63에서 helper가
  player의 `currentItem`까지 기다리도록 수정했고, macOS 15 CI와 CodeQL의 Actions·Swift
  분석이 통과했다. v0.3.6 태그는 이동·재사용하지 않으며 해당 태그의 GitHub Release는
  게시되지 않았다. 후속 릴리스는 v0.3.7 (17)로 진행한다.
- PR #63 병합 뒤 main CI (#39598158352)의 첫 macOS 15 Intel 시도에서
  `VideoRendererTests.testMissingQueueItemRequiresRecoveryAndReloadsSelectedContent`가
  초기 `AVPlayerItem` 준비 5초 제한에 걸렸다. 같은 커밋의 실패 작업을 재실행하자
  macOS 15 ARM64/Intel과 CI Gate가 모두 통과했다. 코드 변경 없이 통과한 일시 실패로
  기록하며, v0.3.7 태그 CI에서 네 runner 결과를 다시 확인한다.
- v0.3.7 태그 CI (#39606112794)는 macOS 26 Intel에서
  `VideoRendererTests.testMissingQueueItemRequiresRecoveryAndReloadsSelectedContent`가
  초기 `AVPlayerItem` 준비 대기 5초를 넘겨 실패했다. macOS 15 ARM64/Intel과 macOS 26
  ARM64는 통과했지만 CI Gate가 실패해 GitHub Release는 생성되지 않았다. v0.3.7 태그는
  이동·재사용하지 않고, 테스트 helper의 대기 시간과 실패 진단을 보완한 v0.3.8 (18)로
  새로 검증한다. PR #64는 AVPlayer 준비 대기를 15초로 늘리고 `.failed` 상태와 timeout 시
  item 상태·오류를 출력한다. macOS 15 PR CI와 CodeQL Actions·Swift 분석이 통과했다.
- v0.3.8 태그 CI (#39610959121)는 macOS 15/26 ARM64/Intel 네 runner에서 모두 통과했고,
  휴대용 앱 ZIP과 checksum을 게시했다. [GitHub Release](https://github.com/hodadako/hikari/releases/tag/v0.3.8)
  ZIP SHA-256은 `6af94ca44616d4a71cfbcff32ec1bd5488f658fff9450f3484e6c67cb84c6137`이다.
- 릴리스 ZIP을 내려받아 `/Applications/Hikari.app`에 설치했다. 설치본은 0.3.8 (18),
  universal x86_64/arm64, 유효한 ad-hoc 서명이며 실행 파일 SHA-256은
  `18d391230e2c0fc543ac714bdae7bffec7d0b7d8e04b1c79ce7f3ec7cdd2ffa2`다.
  설치 전후 `native-lock-active.json` (`f5888a91c965bd2673caa0fc42f743309abed17d117e941184b0ff0661dd9233`)과
  `hikari-storage-migration.json` (`1237442f2fbbb13f53e58dfcbc91bd05e67f7ad76252610e2d24344de7e2fe5f`)
  해시가 같으며 Native Apply/Restore는 실행하지 않았다.
- 알림 권한·시스템 배너·실제 클릭 동작과 장시간 잠자기/다중 디스플레이 복귀는 설치본에서
  수동 확인이 필요하다. 이번 릴리스에서는 Native Apply/Restore를 실행하지 않는다.

## Hikari v0.3.5 (15) — Space 전환 중 화면 크기 변동 수정 (2026-09-19)

### 이슈와 영향

- v0.3.4에서 데스크톱 Space 전환 직후 검은 프레임은 제거됐지만, 복구 중 두 번째
  desktop `NSWindow`를 만들고 교체하는 순간 영상이 약간 확대·축소되어 보일 수 있었다.
- Space 애니메이션 중 transient `NSScreen` geometry를 읽어 창 frame을 갱신하는 경로도
  화면 크기 변동을 유발할 수 있었다.

### 조치

- display마다 하나의 `NSWindow`를 유지하고, 기존 `WallpaperPlayerView` 내부의
  `AVPlayerLayer`만 뒤에서 준비해 첫 프레임이 준비된 뒤 교체한다. 창 order/frame을
  교체하지 않으므로 WindowServer의 desktop geometry 재평가를 피한다.
- Space 초기·settled 복구에서는 all-Spaces membership와 ordering만 재확인한다.
  물리 display geometry는 display-parameter recovery 경로에서만 적용한다.
- replacement layer가 3초 안에 준비되지 않으면 기존 layer와 창을 유지한 채 replacement만
  정리한다. 공유 `AVPlayer`, current item, 재생 위치·의도·음소거 상태는 유지한다.

### 검증

- `xcodegen generate` 통과.
- Hikari Debug `xcodebuild ... build` 통과.
- `xcodebuild ... build-for-testing`에서 Hikari 앱과 core/native/wallpaper 테스트 번들
  컴파일 통과.
- 샌드박스 밖 Xcode 테스트에서 core/native 81개와 wallpaper surface 테스트 6개,
  총 87개 테스트가 모두 통과했다. 새 테스트는 반복 복구 중 window ID·geometry가
  유지되고, 두 번째 창이 생기지 않으며, unready replacement timeout 뒤 기존 layer가
  남는지 확인한다.
- 전체 Xcode SDK를 명시한 `scripts/build-hikari.sh`로 ad-hoc 빌드·strict signature
  검증·설치를 통과했다. `/Applications/Hikari.app`은 `0.3.5 (15)`,
  `com.hodadako.Hikari.NativeLocal`이며 설치본 executable SHA-256은
  `ed7c69e2b250f9b01c2875a8457521c1e5de21546985f585735ea40b33ed9cdc`다.
- 실행 후 pre-Hikari `Lumina` 사용자 저장소가 canonical Hikari 저장소로 병합되고
  `Lumina.archived`로 보존된 것을 확인했다. 기존 `active` Native Lock transaction은
  Restore하지 않았고, user/system wallpaper store에는 이 수정 때문에 Apply/Restore를
  수행하지 않았다.
- 변경 전후 `git diff --check` 통과. 실제 Space 왕복과 다중 physical display 조합은
  설치 후 수동 확인 범위다.

### 남은 제약

- macOS의 Mission Control 실제 Space 애니메이션은 자동 입력으로 신뢰성 있게 재현하지
  않으므로, 설치본에서 여러 Space를 왕복해 검은 프레임과 확대·축소가 모두 사라졌는지
  사용자가 확인해야 한다.
- Native Lock transaction은 이번 수정·검증에서 적용하거나 복원하지 않는다.

## Hikari v0.3.4 (14) — Space 전환의 일시적인 검은 프레임 수정 (2026-09-11)

### 이슈와 조치

- 독립 Space 전환의 settled 복구가 표시 중인 모든 창을 먼저 닫고 새 검은 창을
  표시했다. 첫 영상 프레임까지 공백이 생겼고, 공유 player의 불필요한 seek도 발생했다.
- 기존 창 뒤에서 새 surface를 준비하고 첫 프레임이 준비된 display부터 교체한다.
  같은 player/item/재생 위치·음소거·Pause 의도를 유지한다. Space 복구를 제거하거나
  모든 화면에 독립 player를 도입하지 않는다.
- 중복 요청, 준비 실패의 3초 timeout, 콘텐츠 교체·종료·display 변경에서 pending
  surface가 누적되거나 뒤늦게 표시되지 않도록 정리한다.

### 검증

- `swift test --parallel`: 기존 core/native 81개 통과.
- `xcodegen generate` 및 Hikari Debug `xcodebuild ... test`: 기존 81개와 새
  `HikariWallpaperTests` 6개, 총 87개 통과. 새 target은 실제 AppKit 창과
  AVPlayerLayer를 사용하는 Xcode 전용 테스트이며 SwiftPM 검사에는 포함되지 않는다.
- 새 테스트는 20회 surface 교체 중 준비된 창의 연속성·공유 player/item 유지,
  Pause 상태의 시간·rate 보존, 30회 중첩 요청과 Fill/Fit 변경, 종료, 콘텐츠 제거,
  첫 프레임 미준비 timeout에서 기존 창 보존을 검사한다.
- macOS 26 로컬의 밝은 H.264 영상과 ScreenCaptureKit 60fps 캡처로 복구 함수
  20회를 비교했다. 수정 전 498개 sample 중 검은 중앙 영역 1개, 수정 후 496개 중
  0개였다. 이 비교는 Native Lock transaction을 적용하거나 복원하지 않는다.
- Debug 앱 빌드와 `git diff --check` 통과. 원시 진단 코드·CSV·로그는
  `/tmp/hikari-space-validation/`에 있으며 임시 파일의 영구 보관은 보장하지 않는다.
- 직접 빌드·ad-hoc 서명 검사를 통과한 수정본을 `/Applications/Hikari.app`에 설치하고
  절대 경로로 재실행했다. 설치본과 빌드 산출물의 executable SHA-256이
  `7ff09f960b3492e6b2339cc9f0874d36c0585964123b27a423bcfc246c9aec0d`로 일치한다.
  재시작 뒤 settings·active marker·13개 journal·Aerial manifest의 총 16개 hash가
  모두 이전과 같고, 기존 transaction은 active, 재생 설정은 playing·muted·Fill이다.
- 2026-09-11 설치본의 동일 executable hash와 실행 PID 유지(약 11시간 경과),
  연결된 내장 화면의 desktop-level window 1개를 확인했다. 사용자는 수정본의 실제
  데스크톱 전환에서 검은 화면이 없는 것 같다고 보고했다. 이는 실사용 확인이며,
  자동화된 실제 Space 왕복 20회 또는 모든 다중 디스플레이 조합의 검증은 아니다.
- 첫 v0.3.3 후보의 Release 앱 빌드, bundle version `0.3.3 (13)`, ad-hoc 서명 및
  `codesign --verify --deep --strict` 로컬 검증을 통과했다.
- v0.3.4의 보완한 wallpaper 테스트 6개, Release 빌드, bundle version `0.3.4 (14)`,
  ad-hoc 서명 및 strict verification도 로컬에서 통과했다.
- v0.3.4 tag CI `34537904150`에서 macOS 15/26 ARM64·Intel 네 환경의 build/test,
  Codecov upload, package, release publish, CI Gate가 모두 통과했다. 각 환경의
  wallpaper 테스트 6개도 실패 없이 실제 실행된 것을 job log로 확인했다.
- 게시된 GitHub Release ZIP을 내려받아 checksum, strict signature 및 bundle version
  `0.3.4 (14)`를 확인했다. ZIP SHA-256은
  `57239dc379f031b4443f1dbba3a9dac9a95e936fdd376435ee2387d583765117`이다.

### 검증 범위

- 실제 Mission Control·데스크톱 왕복은 자동 입력의 성공 응답만으로 확인하지 않는다.
  이번 실제 전환의 최종 화면은 사용자의 실사용 보고로 확인했다. 자동 입력을 통한
  Space 전환 알림 검증은 통과로 기록하지 않는다.
- 사용자 실사용 확인에 사용한 로컬 수정본은 0.3.2 (12)였다. 후속 배포는
  `MARKETING_VERSION=0.3.4`, `CURRENT_PROJECT_VERSION=14`, 새 태그 `v0.3.4`로
  구분한다. 기존 `v0.3.2`와 실패한 후보 `v0.3.3` 태그는 유지한다.
- 배포 asset은 기존과 같이 ad-hoc 서명·비공증이며, Native Lock의 macOS
  15 root catalog / macOS 26 user Aerial 지원 범위를 유지한다.

## Hikari v0.3.3 (13) — 릴리스 CI 실패로 미게시 (2026-09-11)

- tag CI `34537513600`의 macOS 15 Intel에서 Pause 직후 시간이 765325ns에서
  921361ns로 약 0.156ms 더 진행되어 raw `CMTime` equality 테스트가 실패했다.
  macOS 26 ARM64·Intel은 통과했지만 전체 gate가 실패해 GitHub Release는 게시하지 않는다.
- v0.3.4 테스트는 30fps 원본 한 프레임 이내의 시간 보존을 검사하고,
  `AVPlayerItem.timeJumpedNotification`이 발생하지 않는지도 별도로 검사한다.
  제품의 표면 교체 구현은 동일하며, 이미 push한 v0.3.3 태그를 이동하지 않는다.

## Hikari v0.3.2 (12) — 2026-09-06

### 이슈와 영향

- Hikari main migration 이후의 Native Lock 준비 cache·background preparation과 steady-state
  footprint 개선을 normal Hikari release에 포함한다. 배포 asset은 기존 정책대로 ad-hoc 서명·비공증이다.
- macOS 15 root catalog와 macOS 26 user Aerial catalog는 서로 다른 안전 경로를 유지하며,
  실제 Native Lock Apply·Restore와 lock/unlock 왕복은 이 빌드 설치만으로 자동 수행하지 않는다.

### 조치

- 최신 `main`의 Hikari 이름·canonical 저장소·Native Lock transaction guard와 background
  preparation 변경을 v0.3.2 (build 12) 기준으로 묶었다.
- 2026-09-05 구형 설치본의 CPU·메모리 실측과 자동화 한계를 문서화하고, 릴리스 전 검증에서
  실제 소스 빌드와 설치본을 혼동하지 않도록 했다.

### 검증

- `swift test --parallel`: 81개 테스트 통과.
- `xcodegen generate` 및 Xcode 26.6 `xcodebuild ... test`: HikariCoreTests 36개와
  HikariNativeLockTests 45개, 총 81개 통과.
- `scripts/build-hikari.sh` 구문 검사, Native Local ad-hoc 서명과
  `codesign --verify --deep --strict` 통과.
- `/Applications/Hikari.app` 설치본의 bundle version `0.3.2 (12)`과
  `com.hodadako.Hikari.NativeLocal` 식별자를 확인했다.
- GitHub Actions tag run `33985424152`에서 metadata gate, macOS 15/26 ARM64·Intel
  build/test, Codecov, release package와 publish, CI gate가 모두 성공했다.
- GitHub Release asset을 내려받아 `shasum -a 256 -c`와 strict 서명을 확인한 뒤 설치했다.
  `Hikari-macOS-portable.zip` SHA-256은
  `381d41de3c5e63750448bb462b2f61b02454dfa4a5ea6c3a5419223ba369868c`이다.

### 남은 제약

- 정상 release tag는 `MARKETING_VERSION`과 일치하는 `v0.3.2`만 사용한다. literal `hikari` 또는
  별도 `hikari-v*` channel은 이 저장소의 release workflow 대상이 아니다.
- macOS 15/26 실제 장비에서 Native Lock Apply → lock → unlock → Restore와 첫 실행 migration은
  여전히 수동 검증 범위이며, 이번 설치에서는 system/user wallpaper store를 쓰지 않았다.

## Unreleased — Hikari naming consolidation

### 이슈와 영향

- shipped app은 Hikari지만 소스·테스트 디렉터리, SwiftPM/Xcode 타깃, Swift 타입,
  bundle ID, 저장소 경로, 문서와 legacy archive에 pre-Hikari 제품명이 남아 있었다.
- 이름만 기계적으로 바꾸면 기존 사용자 라이브러리와 macOS 15 root-owned Native Lock
  journal을 찾지 못해 콘텐츠가 비어 보이거나 Restore 경로를 잃을 수 있었다.

### 조치

- 현재 제품의 디렉터리·모듈·타깃·테스트·타입·bundle identifier·로그 subsystem·
  archive를 `hikari`/`Hikari` casing으로 통일했다.
- canonical 사용자 저장소를 `~/Library/Application Support/Hikari`로 전환했다.
  pre-Hikari 일반·Native Local 저장소 이름은 runtime byte compatibility table로만
  해석하고, 발견된 모든 source를 우선순위대로 병합해 기존 충돌 우선순위·recoverable
  archive 규칙을 유지한다.
- macOS 15 신규 system catalog asset/category와 root support 경로는 Hikari identity를
  사용한다. 기존 transaction Restore는 predecessor journal root와 category UUID도
  인식해 적용된 상태를 고립시키지 않는다.
- CI metadata gate에서 tracked content와 path에 퇴역 제품명이 다시 들어오면 실패하도록
  고정했다.

### 검증

- 대소문자 무관 tracked content/path 검색에서 퇴역 제품명 0건을 확인한다.
- `swift test`의 HikariCore/HikariNativeLock 전체 81개 테스트를 통과한다.
- `xcodegen generate`, Hikari Debug build와 Xcode test를 통과한다.
- `scripts/build-hikari.sh` 구문 검사와 새 module/bundle 입력의 read-only preflight를
  통과한다.

### 남은 제약

- bundle identifier가 Hikari identity로 바뀌므로 predecessor identity를 기대하는 구형
  in-app updater는 새 bundle을 거부할 수 있다. 해당 설치는 이번 전환에 한해 release
  asset을 수동 교체해야 하며, 이후 Hikari identity 내 업데이트는 정상 경로를 사용한다.
- 실제 pre-Hikari 사용자 저장소 병합과 macOS 15 active root transaction Restore는
  system state를 다루므로 release 전 실제 장비에서 한 번 수동 확인한다.

## Unreleased — Hikari steady-state footprint reductions

### 이슈와 영향

- macOS 26.6.2에서 3840×2160 H.264 wallpaper를 재생하는 Hikari의 physical footprint는
  약 152~164MB, CPU는 약 6.7~7.9%로 관측됐다. 50MB 메모리 목표를 넘으며, 숨긴 설정 창의
  SwiftUI view graph와 1024px 메뉴 막대 artwork, active transaction이 없어도 반복하던
  Native Lock 유지보수 작업이 steady-state 비용에 포함됐다.

### 조치

- 설정 창을 닫으면 창 자체와 메뉴 막대 앱은 유지하되, 숨겨진 `NSHostingController`를
  해제하고 다음 Settings 열기에서 다시 만든다.
- 메뉴 막대 artwork와 custom menu-bar icon의 정규화 canvas를 1024px에서 256px로 줄이고,
  기존 6.25% visual margin 및 화면 표시 크기는 유지한다. Finder/App icon의 1024px canvas는
  변경하지 않는다.
- Native Lock 유지보수 task는 active transaction이 있을 때만 실행한다. modern mapping이
  정상인 5초 주기에는 `BackdropWallpaper` 확인을 위한 `killall`을 실행하지 않고, 실제
  reconcile write 직전에만 해당 renderer를 종료한다.

### 검증

- `swift test --parallel` 72개 통과.
- `xcodegen generate`, Hikari Debug Xcode test 72개 통과.
- 실제 4K desktop video 재생의 end-to-end memory는 VideoToolbox/WindowServer surface도
  포함하므로, 새 app bundle을 실행한 뒤 같은 영상·display 상태에서 physical footprint를
  다시 비교해야 한다.

### 남은 제약

- 4K source frame과 hardware decode surface가 전체 비용의 대부분을 차지한다. 원본 화질을
  자동으로 낮추지 않으며, 50MB 목표를 재생 중에도 요구한다면 별도 opt-in 성능 profile과
  display/Space/wake 수동 회귀 검증이 필요하다.

## Unreleased — Hikari main migration

### 이슈와 영향

- 다음 normal Hikari release 기준은 pre-Hikari `v0.3.1` 다음 버전인 `v0.3.2`
  (`CURRENT_PROJECT_VERSION=12`)로 정한다. 이전 Hikari 전용 `0.1.10 (11)` version line은
  normal release channel로 재사용하지 않는다.
- Hikari가 유일한 shipped app이 되며, pre-Hikari 화면 보호기·event-tap 코드는
  `Archive/HikariLegacy`로 이동하고 정상 `vX.Y.Z` release의 제품 이름과 asset은
  Hikari로 통일한다.
- pre-Hikari 사용자의 일반·Native Local 저장소는 Hikari canonical 저장소로 첫 실행에
  병합한 뒤 삭제하지 않고 `.archived`로 보존한다.
- 미완료 Native Lock transaction 또는 실패한 storage migration이 있으면 앱 업데이트를
  차단하고 Restore 또는 migration 복구를 먼저 요구한다.

### 조치

- 설정의 Lock Screen 탭을 제거하고 General과 About만 남겼다. macOS 26에서는 General에서
  영상을 가져오거나 선택하면 Native Lock Aerial transaction을 자동 적용하며, 일반 화면에는
  별도 Apply 버튼을 보이지 않는다. Restore·recovery 상태만 General 안에 조건부로 남긴다.
- `NativeStorageMigration`을 추가해 콘텐츠 ID·미디어·썸네일·설정·아이콘·Native Lock
  journal·macOS 15 `Index.plist`를 idempotently 병합하고, canonical 충돌은 기존 파일을
  우선하도록 했다.
- 정상 CI의 build/test, macOS 15·26 ARM64/Intel Codecov, package, release 경로를 Hikari
  scheme와 `Hikari-macOS-portable.zip`으로 전환하고 별도 `hikari-v*` channel을 제거했다.
- PR 비용을 줄이기 위해 PR에서는 대표 macOS 15 runner의 Debug build/test만 실행하고,
  `main` push와 정상 `vX.Y.Z` tag에서만 macOS 15·26 ARM64/Intel 전체 build/test와 Release
  bundle 검사를 수행하도록 CI matrix를 분기했다.
- 사용자·기여자 표면과 번들 asset/helper 이름을 Hikari 기준으로 정리하고, 구형 PRD와 IDE
  모듈 파일은 legacy archive 또는 Hikari 이름으로 이동했다. canonical 경로·bundle ID·내부
  Codable/module 식별자는 기존 설치·데이터 호환성을 위해 유지한다.
- Updater가 Hikari bundle, executable, bundle ID, version, ZIP checksum, ad-hoc signature를
  확인하도록 했다. README와 architecture/guardrail 문서를 Hikari 단일 제품 기준으로 갱신했다.
- 메뉴 막대의 **Settings** 동작은 transient 팝오버를 먼저 닫은 뒤 별도 설정 창을 연다. 메뉴
  막대 근처에 팝오버가 남는 상태와 설정 창을 혼동하지 않도록 했다.
- 일반 wallpaper의 다중 디스플레이 표시는 화면별 독립 `AVQueuePlayer` 대신 공유 `AVPlayer`
  하나와 화면별 `AVPlayerLayer`를 사용한다. 로컬 4K 영상의 해상도·코덱을 낮추지 않고 중복
  디코더와 forward buffer를 제거하며, 플레이어 오류 때만 같은 공유 item을 재생성한다.

### 검증

- `swift test --parallel` 통과(72개).
- `xcodegen generate`, Hikari Debug/Release build, Hikari Xcode 전체 test 통과(72개).
- 임시 설치 경로에서 `scripts/build-hikari.sh`를 실행해 ad-hoc 서명, Hikari bundle
  identity, `hikari-native-tool` embedded one-shot tool, Hikari asset 이름,
  `Hikari-macOS-portable.zip` 생성과 SHA-256/`codesign --verify --deep --strict` 검증을
  통과했다. 설치본 실행·종료 smoke test도 통과했다.
- GitHub Actions `workflow_dispatch` run `32651433373`에서 metadata gate와 macOS 15
  ARM64/Intel, macOS 26 ARM64/Intel Hikari build/test/release bundle checks가 모두
  성공했다. non-tag 실행에서 release coverage, package, publish job이 의도대로 skipped
  된 것도 확인했다.
- macOS 26.6.2에서 General의 다른 영상을 선택해 새 `userAerials` transaction이
  자동으로 active가 되는 것을 확인했다. 35초 안정화 뒤 Hikari를 종료해도 새 asset의
  manifest·`Index.plist` mapping과 Aerial video·preview 파일이 유지됐다. 설정 탭은
  General과 About만 보였고, Restore는 active transaction이 있을 때 General 안에만 보였다.
- Apple AVFoundation 문서의 `AVPlayerLayer(player:)`는 같은 player에 임의 개수의 layer를
  만들 수 있다고 명시한다. `preferredMaximumResolution`과 `preferredForwardBufferDuration`은
  각각 HLS 다운로드와 network-ahead buffer 설정이므로, 로컬 파일의 화질을 낮춰 메모리를
  줄이는 수단으로 사용하지 않는다.

### 남은 제약

- 실제 macOS 15/26 장비에서 Native Lock Apply → lock/unlock → Restore와 첫 실행 migration을
  수동 확인해야 한다.
- 릴리스 전에는 `MARKETING_VERSION`과 normal `vX.Y.Z` tag를 새 버전으로 함께 올려야 한다.

## Historical — Hikari ad-hoc release channel

### 이슈와 영향

- Hikari는 Native Local compile/test와 별도 ad-hoc release asset을 게시할 수 있는
  경로로 분리되어 있으며, 첫 Hikari tag 전에는 pre-Hikari Portable 릴리스에 포함되지
  않는다.
- Hikari `0.1.9 (10)` preflight 변경에서 Native Local CI 테스트 helper의 명시적 `return`이
  누락되어 macOS 15·26 Unit test compile이 실패했다.

### 조치

- `hikari-vX.Y.Z` tag 전용 Hikari Release workflow를 추가했다. macOS 15·26 build/test와
  Release bundle isolation을 통과한 뒤 현재 ad-hoc 서명 구조로 Hikari ZIP과 SHA-256
  checksum을 만들고 별도 GitHub Release asset으로 게시한다.
- pre-Hikari Portable release workflow와 Hikari release를 분리하고, Hikari version/build
  값을 tag·bundle plist·package output에서 검증한다.
- 테스트 helper의 plist 생성식에 명시적 `return`을 추가했다.
- transaction backup/hash 검증, `Linked` topology 안전성, macOS major-version guard,
  Restore 및 외부 writer 보호 같은 Native Lock runtime guard는 유지한다.

### 검증

- 실패 run `32564671678`과 최신 run `32587430131`의 원인이 테스트 helper의 missing return임을
  확인하고 수정했다.
- Hikari package workflow는 ad-hoc signing, `codesign --verify --deep --strict`, ZIP
  checksum 검증 및 Hikari bundle version/isolation 검사를 포함한다.
- PR과 `workflow_dispatch`에서는 macOS 15·26 build/test, ad-hoc package, signature 및
  checksum 검증을 수행하며 GitHub Release 생성은 하지 않는다. 실제 release tag 실행,
  GitHub asset 다운로드 후 checksum, Gatekeeper 경고, macOS 15 관리자 승인 동작의 수동
  검증은 첫 Hikari release tag에서 수행해야 한다. Hikari는 Hikari의 선택적 전역 event-tap
  단축키를 사용하지 않으므로 Accessibility/Input Monitoring 권한 재승인은 이 release
  경로의 검증 항목이 아니다.

### 남은 제약

- Hikari release asset은 Developer ID/notarization이 아닌 ad-hoc·비공증 실험용 배포다.
  앱 내 자동 업데이트에는 포함하지 않는다.
- 실제 release tag를 push하기 전, 현재 Hikari `0.1.10 (11)`의 macOS 15·26 Native Local
  CI와 release workflow를 다시 통과시켜야 한다.

## Hikari v0.1.10 (11) — 2026-08-23

### 이슈와 영향

- macOS 26의 새 사용자 index가 `Desktop`·`Idle`만 가진 Mac에서는 Hikari가 Lock Screen
  적용 전에 사용자가 별도 Apple Aerial 선택을 해야 했다.
- 사용자가 확인한 외부 앱은 실행 직후 기존 Apple Aerial asset을 선택해 `Linked` topology를
  materialize한 뒤 적용을 진행했다.
- 세로 영상의 원본과 Aerial용 변환본은 모두 1080×1920 및 정상 transform인데도 Lock Screen에서
  영상이 위아래로 늘어져 보였다. 기존 `Linked` choice의 `EncodedOptionValues`가 문자열
  `$null`인 상태였다.

### 조치

- Native Local Hikari는 macOS 26 첫 실행 시 선택 영상이 있고 active/recovery transaction이
  없으면 자동 Apply를 시작한다.
- `Linked`가 없으면 기존 user Aerial manifest에서 media와 preview가 실제로 존재하는 Apple
  asset을 읽고, 현재 `com.apple.spaces`와 NSScreen display ID로 `SystemDefault`·Space·display
  linked topology를 transaction 안에서 준비한다. Desktop/Idle 값은 fallback으로 사용하지 않는다.
- 원본 `Index.plist`를 먼저 transaction backup하고 materialized index hash를 journal에 남긴다.
  Apply 또는 Restore 중간에 중단돼도 원본 hash와 materialized hash를 비교해 외부 변경을 보존한다.
- Hikari 영상은 macOS 26 Aerial renderer가 요구하는 video-only 10-bit HEVC Main10 형식으로
  준비한다. 자동 초기화와 Hikari manifest/media/index 변경은 `WallpaperAgent`와
  `WallpaperAerialsExtension`을 정지한 구간에서 수행한다.
- Apply와 active 유지보수 직전에 실행 중인 `BackdropWallpaper` helper만 종료한다. Backdrop의
  manifest/media record는 보존한다.
- macOS 26 `Linked` choice를 갱신할 때 기존 바이너리 `EncodedOptionValues`를 보존하고, 값이
  없으면 바이너리 plist의 `values.placement.picker._0.id = FillScreen`을 기록한다. 새로
  materialize하는 Linked topology에도 같은 옵션을 넣어 Aerial renderer의 레거시 stretch
  fallback을 피한다. macOS 15의 전체 choice 경로에는 이 modern placement 값을 쓰지 않는다.

### 검증

- 성공 외부 앱의 실제 결과와 비교해 `Linked` path, `Type: linked`, nested `Configuration`
  `{assetID: ...}` 구조를 확인했다.
- 격리된 transaction 단위 테스트에서 `Desktop`·`Idle`만 있는 index를 materialize한 뒤
  Restore하면 원본 bytes가 그대로 돌아오는지 검증했다.
- Native Local 직접 빌드·ad-hoc 서명 검증 통과. Command Line Tools 환경의 XCTest 실행은
  `XCTest` 모듈 부재로 여전히 실행할 수 없으며 전체 Xcode CI에서 최종 확인한다.
- 최신 옵션 수정본을 빌드·설치한 뒤 transaction `4F264DEE-DEA1-427F-BBBB-3B033D1F2918`가
  `active`가 됐고, 실제 user `Index.plist`의 Linked option을 바이너리 plist로 읽어
  `FillScreen` 값을 확인했다. Native Local 빌드는 통과했으며, Command Line Tools 환경에서는
  `XCTest` 모듈 부재 제약이 계속되어 회귀 테스트는 full Xcode CI에서 실행해야 한다.
- `FillScreen` 옵션만으로는 세로 원본이 늘어지는 현상이 없어지지 않아, Apple 로컬 Aerial
  영상이 사용하는 16:9 가로 캔버스(1920×1080)를 기준으로 다시 수정했다. 세로 원본은 이
  캔버스 중앙에 비율을 유지해 letterbox로 합성하고 10-bit HEVC로 인코딩한다. 소스 transform은
  합성 transform에 한 번만 반영하며, 회전 영상도 같은 fit geometry를 사용한다.
- 16:9 합성 후에도 원본 `AVAssetTrack`을 `AVAssetReaderVideoCompositionOutput`에 직접
  넘기면 portrait 프레임의 source-space origin이 다시 적용돼 왼쪽으로 밀렸다. 입력을
  identity preferred transform의 `AVMutableCompositionTrack`으로 중립화한 뒤 Hikari의
  합성 transform만 적용하도록 수정했다. 임의의 pixel 보정값은 추가하지 않았다.

### 남은 제약

- 자동 Apply는 선택 영상이 이미 있고 macOS 26 user Aerial manifest에 로컬 Apple asset이
  하나 이상 있어야 한다. Apple manifest나 Space/display ID를 추측 생성하지 않는다.
- Native Local은 source build와 별도 ad-hoc release asset으로 게시할 수 있으며 앱 실행 시
  실제 user wallpaper를 변경하므로, 적용 중 같은 wallpaper store를 수정하는 외부 앱을
  동시에 실행하지 않는다.
- Hikari가 자동으로 종료하는 것은 알려진 `BackdropWallpaper` renderer process뿐이다. 다른
  wallpaper 도구가 같은 store를 쓰면 먼저 종료해야 하며, Hikari는 이를 임의로 제거하지 않는다.
- 실제 Lock Screen에서 세로 영상이 늘어나지 않는지와 FillScreen의 가장자리 crop 여부는 이
  Mac에서 잠금·해제 수동 확인이 필요하다. 옵션 타입/값과 영상 metadata만으로 최종 화면
  렌더링을 보증할 수는 없다.
- 새 가로 캔버스 변환본으로 다시 Apply한 뒤 잠금·해제하는 수동 검증이 남아 있다. 16:9
  캔버스와 다른 display 비율에서는 검은 letterbox가 보일 수 있지만 원본 영상은 비율을
  유지해야 한다.
- 중앙 정렬 수정본을 Native Local로 다시 Apply한 transaction
  `61F4266D-F52F-42D4-8404-F5B69098A742`가 `active` 상태이고, 생성된 Aerial thumbnail
  `1280×720`의 비검정 영역이 `x=434…844`(중심 `639`, canvas 중심 `640`)로 측정됐다.
  30초 후에도 같은 geometry와 active mapping을 유지했다. 최종 Lock Screen surface의
  display별 crop 여부는 잠금·해제 수동 확인이 필요하다.

## Hikari v0.1.9 (10) — 2026-08-22

### 이슈와 영향

- 현재 Mac의 macOS 26 `Index.plist`가 `Desktop`·`Idle`만 가진 topology에서는
  Native Lock Apply가 Aerial manifest/media를 먼저 준비한 뒤 `Linked` choice가 없음을
  발견했다. 이 경우 적용할 Lock Screen target은 없지만 recovery-only journal이 남을 수 있었다.

### 조치

- macOS 26 Apply는 media 준비·transaction 생성·Aerial manifest 쓰기 전에 read-only로
  Apple-materialized `Linked` choice를 검사한다. 없으면 어떠한 Native Lock 파일도 쓰지 않고,
  System Settings에서 Apple Aerial을 선택·다운로드하라는 오류를 반환한다.
- 비교한 성공 Mac의 active `userAerials` transaction은 원본에 8개 `Linked` choice가 있었고,
  topology 정리 뒤에도 2개가 active Hikari asset을 가리켰다. `Desktop`과 `Idle`은 계속
  변경 대상이 아니다.

### 검증

- 격리된 index에서 Apple-materialized `Linked` choice가 있으면 preflight가 통과하고,
  `Desktop`·`Idle`만 있으면 거부하는 단위 테스트를 추가했다.
- 현재 Mac과 성공 Mac의 journal/index를 읽기 전용 비교해, 성공 기록의 provider와 nested
  configuration 구조가 동일한 Aerial `Linked` choice임을 확인했다.

### 남은 제약

- Apple이 `Linked` choice를 materialize하는 lifecycle은 macOS가 소유한다. Hikari는 그
  구조를 만들거나 Desktop/Idle choice를 대체하지 않는다.

## Hikari v0.1.8 (9) — 2026-08-22

### 이슈와 영향

- macOS 26 Native Lock transaction의 applied manifest hash가 외부 변경으로 달라진 상태에서 Restore하면, 현재 transaction 외의 Hikari asset이 공유하는 Hikari category까지 제거해 외부 asset을 orphan할 수 있었다.

### 조치

- 선택적 Restore는 현재 transaction asset만 제거한다. 남아 있는 Hikari asset이 shared category/subcategory를 참조하면 category record를 보존한다.

### 검증

- 외부 Hikari asset을 manifest에 추가한 뒤 현재 transaction을 Restore해, 현재 asset만 사라지고 외부 asset과 Hikari category가 남는 단위 테스트를 추가했다.

### 남은 제약

- `Linked` Lock Screen choice가 없는 현재 Mac에서는 Native Lock Apply를 계속 차단한다. Restore는 failed transaction의 manifest/media 정리에만 사용한다.

## Hikari v0.1.7 (8) — 2026-08-22

### 이슈와 영향

- 설정 창의 영상 라이브러리가 portrait 영상을 썸네일 프레임에 맞추기 위해 aspect-fill crop을 사용했다. 위아래가 잘리고, 이전 버전에서는 clip 순서에 따라 행 밖에 그려질 수도 있었다.

### 조치

- 공용 `ThumbnailView`를 검은 배경의 고정 프레임 안에서 aspect-fit으로 그리도록 바꿨다. 영상 전체가 라이브러리와 메뉴 팝오버의 `72×44pt` 프레임 안에 보이며, 남는 공간은 letterbox로 처리한다.

### 검증

- Native Local 전체 빌드와 ad-hoc 서명 검증으로 SwiftUI 앱 소스·bundle version을 확인한다.

### 남은 제약

- portrait 및 landscape 영상의 실제 표시 품질은 설정 창에서 수동 확인이 필요하다.

## Hikari v0.1.6 (7) — 2026-08-22

### 이슈와 영향

- 2개와 3개 디스플레이를 오갈 때 최종 topology 확인이 연결되지 않은 화면까지 포함해 모든 `AVPlayerLayer`를 재생성했다. 각 영상이 다시 준비되며 화면이 버벅였다.
- 설정과 메뉴 막대의 영상 썸네일은 호출자가 크기를 제한한 뒤 내부 clip을 적용했다. 세로 비율 썸네일이 자신의 intrinsic bounds로 먼저 그려져 설정 창 밖으로 보일 수 있었다.
- 이 Mac의 macOS 26.6.1에는 backend 정보가 없는 구형 Native Lock journal이 `recoveryRequired`로 남아 있었다. 기록된 오류는 macOS 26에서 구형 helper가 system write 전에 거절된 경우였지만, 이후 Native Lock Apply까지 막혔다.

### 조치

- display 전환의 최종 pass는 topology와 실제 playback 오류만 조정한다. wake와 Space 복구의 명시적 surface rebuild는 유지하되, display 추가/제거만으로 건강한 기존 session을 다시 만들지 않는다.
- `ThumbnailView`가 제안된 고정 크기 안에서 먼저 frame·clip·compositing을 적용하도록 바꿨다.
- macOS 26의 정확한 legacy-helper preflight 실패(backend 없음, user/system applied hash 없음, 알려진 거절 오류)만 `Clear Failed Preparation`으로 journal을 완료 처리할 수 있게 했다. 실제 mapping 또는 manifest가 적용됐을 가능성이 있는 transaction은 이 경로로 절대 해제하지 않고 Restore를 계속 요구한다.

### 검증

- Native Lock의 알려진 무변경 preflight failure는 해제되고 applied mapping hash가 있는 journal은 해제되지 않는 단위 테스트를 추가했다.
- SwiftPM/XCTest는 활성 developer directory가 Command Line Tools를 가리켜 실행하지 못했다. 전체 Xcode 환경의 Native Local CI 또는 로컬 full Xcode에서 최종 빌드·테스트가 필요하다.

### 남은 제약

- 실제 디스플레이 연결·해제의 프레임 연속성과 세로 영상 썸네일 clipping은 이 Mac에서 수동 확인이 필요하다.
- macOS 26의 실제 Native Lock Apply → lock → unlock → Restore는 Aerial store를 수정하므로 사용자가 Hikari에서 명시적으로 수행해야 한다. 구형 transaction에 user/system applied hash가 있으면 원래 macOS 15에서 Restore해야 한다.

## Unreleased — macOS 26 Native Lock 초기화 및 구형 헬퍼 실행 수정

### 이슈와 영향

- macOS 26에서 Native Lock 적용 시 `The Native Lock helper failed: Native Lock system writes are not enabled for macOS 26.` 오류가 발생했다. `restore()`에서 `journal.backend == nil`인 구형 저널이 macOS 26에서도 `runPrivilegedTool()`로 라우팅됐기 때문이다.
- macOS 26에서 Apple Aerial 카탈로그가 초기화되지 않은 경우 `entries.json`이 없어 `apply()` 중 저수준 파일 없음 오류가 발생했다.
- `build-native-local.sh`가 기존 Hikari 프로세스를 종료하지 않고 번들을 교체해, 구형 실행 파일이 새 번들 파일을 계속 사용할 수 있었다.

### 조치

- `NativeLockRuntimeBackend` 열거형(`legacySystemCatalog`, `userAerials`, `unknownLegacy`)을 추가해 백엔드를 명시적으로 결정한다. `nil` 백엔드 저널은 macOS 26에서 `unknownLegacy`로 처리하고 `legacyTransactionUnsupportedOnCurrentOperatingSystem` 오류를 반환한다.
- `runPrivilegedTool()`에 방어적 macOS 26 가드를 추가해 라우팅 오류가 있어도 헬퍼를 실행하지 않는다.
- `NativeLockModernTransactionManager.apply()`에서 `entries.json` 부재 시 `aerialCatalogMissing` 도메인 오류를 반환한다.
- `NativeLockSafetyInspector`에 Aerial 카탈로그 사전 검사를 추가하고 `aerialCatalogRequired` 안전 상태를 노출한다. 매니페스트 없음·스키마 불일치를 구분한다.
- `build-native-local.sh`가 번들 교체 전 `com.hodadako.Hikari.NativeLocal` 프로세스만 정상 종료 후 SIGTERM으로 처리한다.
- 영어·한국어 로컬라이제이션에 새 안전 상태 문자열을 추가한다.
- `LOCAL_NATIVE_BUILD.md`에 macOS 15/26 백엔드 차이, macOS 26 Aerial 카탈로그 초기화 전제 조건, 재빌드 후 재실행 안내를 추가한다.

### 검증

- `swift build` 및 `swiftc -typecheck -D HIKARI_NATIVE_LOCAL Sources/HikariApp/NativeLockController.swift` 통과.
- `swiftc -typecheck Sources/HikariNativeLock/*.swift` 통과.
- 새 안전 검사 테스트(매니페스트 없음·불일치·정상), 새 오류 모델 테스트, 기존 모던 트랜잭션 테스트 추가. XCTest 실행은 전체 Xcode가 있는 CI에서 확인한다.

### 남은 제약

- `unknownLegacy` 저널(macOS 26에서 `backend == nil` 구형 트랜잭션)은 복원 불가 오류를 반환한다. 해당 트랜잭션은 원래 macOS 15에서 생성됐으므로 macOS 15 환경에서 복원해야 한다.
- macOS 26 실제 장비에서 Aerial 카탈로그 초기화 후 Apply → lock → unlock → Restore 왕복은 수동 확인이 필요하다.

## Hikari v0.1.5 (6) — 2026-08-16

### 이슈와 영향

- 4K H.264 desktop wallpaper를 재생 중인 Hikari의 30초 표본은 CPU 22~24%,
  RSS 약 350MB를 보였다. physical footprint는 약 118MB로 안정적이어서
  지속적인 메모리 증가가 아니라 렌더링 비용이 문제였다.
- 메뉴 막대 반짝임이 무한 SwiftUI symbol effect로 동작해, 영상 재생 외에도
  상태 항목이 계속 display list를 갱신했다.

### 조치

- 메뉴 막대 반짝임은 정적인 표시로 유지한다. macOS 13 fallback도 무한 opacity
  애니메이션 대신 정적 이미지를 쓴다. 기존 아이콘 크기와 위쪽 offset은 유지한다.

### 검증

- `swift build`, native 로컬 앱 빌드 및 ad-hoc 서명 검증을 통과한다.
- Hikari 실행본의 CPU·RSS를 같은 재생 상태에서 다시 표본 추출해 status-item의
  지속 UI 렌더링 비용이 제거됐는지 확인한다.

### 남은 제약

- 3840×2160, 약 39Mbps H.264 영상의 디코딩 비용은 영상 해상도·코덱에서
  발생한다. 앱은 품질을 자동으로 낮추지 않으며, 더 낮은 사용량이 필요하면
  1080p 또는 낮은 비트레이트 영상을 선택해야 한다.

## Hikari v0.1.3 (4) — 2026-08-16

### 이슈와 영향

- unlock의 보조 playback 확인이 display recovery까지 실행해 desktop 영상 surface를
  세 번 재생성했다. Lock Screen 전환 중 이 재생성은 검은 프레임 플래시를 만들 수
  있었다.

### 조치

- unlock 뒤에는 delayed playback state 확인만 실행한다. desktop surface 재생성은
  실제 잠자기 복귀, 디스플레이 변경 및 Space 전환에만 남긴다.

### 검증

- `swift build`, native 로컬 앱 빌드와 ad-hoc 서명 검증을 통과한다.
- unlock 경로가 `scheduleRecovery`를 호출하지 않고 delayed state 확인만 예약하는지
  코드 검사를 수행한다.

### 남은 제약

- 실제 잠금·unlock 전환의 화면 품질은 사용자 수동 확인이 필요하다.

## Hikari v0.1.2 (3) — 2026-08-16

### 이슈와 영향

- unlock 알림 뒤 약 120ms에 `WallpaperAgent`를 재시작해 Lock Screen의 퇴장
  surface와 겹치면서 데스크톱이 번쩍일 수 있었다.
- 기존 Native Lock export는 fast-start를 끈 채 movie header를 media 뒤에 두어,
  고비트레이트 영상의 첫 프레임 준비가 지연될 수 있었다.

### 조치

- unlock 뒤 2초 동안 Lock Screen 전환이 안정될 때까지 기다린 다음 renderer를 한 번
  새로 시작한다. 잠금 중이면 pending 상태를 유지해 다음 안전한 unlock 뒤 처리한다.
- 새 Native Lock 영상은 passthrough 품질을 유지하면서 fast-start MOV로 export한다.
  기존 active transaction의 hash-보호 영상은 자동 변경하지 않는다.

### 검증

- `swift build`, native 로컬 앱 빌드와 ad-hoc 서명 검증을 통과한다.
- 실제 활성 4K 영상에서 movie header가 media 뒤에 있음을 확인하고, 새 export 경로가
  fast-start 옵션을 사용하는 것을 코드·native compilation으로 검증한다.

### 남은 제약

- 기존 적용 영상은 Restore 후 동일 영상을 다시 Apply해야 fast-start layout으로
  교체된다. 실제 잠금·unlock 전환 품질은 사용자 수동 확인이 필요하다.

## Hikari v0.1.1 (2) — 2026-08-16

### 이슈와 영향

- macOS 26 user Aerial backend는 활성 transaction이어도 앱 시작과 unlock 뒤
  `WallpaperAgent` 재시작을 건너뛰었다. 이전 video renderer가 고착되면 다음
  잠금 화면이 검게 표시될 수 있었다.

### 조치

- backend와 무관하게, active transaction의 시작·unlock refresh 요청은
  `WallpaperAgent`를 한 번 새로 시작한다. choice mapping을 재조정해 이미 agent를
  교체한 경우에는 중복으로 재시작하지 않는다.

### 검증

- macOS 26의 실제 active transaction에서 새 Hikari를 실행해 `WallpaperAgent`가
  새 PID로 다시 시작했고, 모든 `Linked` choice가 Hikari asset ID를 유지하는 것을
  확인한다.
- `swift build`, native 로컬 앱 빌드 및 ad-hoc 서명 검증을 통과한다.

### 남은 제약

- 실제 잠금 → unlock → 다음 잠금의 영상 표시 검증은 잠금 세션을 조작하므로
  사용자 수동 확인이 필요하다.

## Hikari v0.1.0 (1) — 2026-08-16

### 이슈와 영향

- Hikari는 별도 bundle ID와 설치 경로를 사용하지만 마케팅 버전은 pre-Hikari app의
  `MARKETING_VERSION`을 공유했고, 로컬 빌드 번호는 항상 `1`로 고정됐다.
  따라서 Hikari 코드를 갱신해도 About과 bundle plist만으로 어떤 빌드인지
  구분하거나 독립적으로 버전을 올릴 수 없었다.

### 조치

- `project.yml`에 Hikari 전용 `HIKARI_MARKETING_VERSION`과
  `HIKARI_BUILD_NUMBER`을 추가하고 첫 독립 기준을 `0.1.0 (1)`로 정했다.
- Hikari Info.plist, Xcode 타깃, 로컬 빌드 스크립트, Native Local CI가 모두
  같은 두 값을 사용·검증하도록 연결했다. pre-Hikari app의 `0.3.1 (1)`과
  release tag 검증은 바꾸지 않았다.

### 검증

- 로컬 Hikari 빌드의 `CFBundleShortVersionString`이 `0.1.0`,
  `CFBundleVersion`이 `1`인지 확인한다.
- Native Local CI의 macOS 15·26 ARM64·Intel Xcode 빌드가 같은 bundle plist 값을
  검사한다.

### 남은 제약

- 당시 Hikari는 source-only 로컬 빌드였으며 앱 내 업데이트, artifact, GitHub Release 또는
  전용 태그를 만들지 않았다. 다음 Hikari 변경 전 `HIKARI_MARKETING_VERSION`과
  `HIKARI_BUILD_NUMBER`을 함께 올린다.

## Unreleased — Native 지속 검증 및 검은 잠금 화면 복구

### 이슈와 영향

- macOS 26 전환을 앞두고 일반 push/PR의 표준 CI는 macOS 15만, Native Local CI도
  macOS 15만 실행했다. 표준 macOS 26 검사는 major release tag에서만 실행돼 일상적인
  변경의 호환성 회귀를 조기에 발견할 수 없었다.
- display/Space 변경 알림이 누락되거나 choice가 적용 뒤 생성되면 일반 wallpaper session과
  Native Lock mapping이 다음 이벤트 전까지 갱신되지 않을 수 있었다.
- 새 데스크탑을 만들거나 Mission Control을 닫은 뒤, 기존 wallpaper `NSWindow`는 남아도
  `AVPlayerLayer`의 WindowServer 표시 표면만 비어 검은 배경이 보일 수 있었다.
- 실제 macOS 15.7.9에서 Native mapping과 system asset은 정상인데도 unlock ramp-down 중
  `WallpaperVideoCore.VideoSampleReadingErrors` Code 4가 발생했다. 고착된
  `WallpaperVideoExtension`은 다음 잠금에서 frame을 enqueue하지 않아 검은 화면을 보였다.
- 잠금/해제 상태를 120ms debounce한 뒤에만 관찰하면 빠른 반복 잠금에서 중간의 locked
  state가 병합될 수 있다. 이 경우 unlock 뒤의 one-shot renderer refresh가 예약되지 않아
  고착된 extension이 다음 잠금까지 남을 수 있었다.
- macOS 26.6.1에서는 manifest schema version 1과 user index의 기본 구조가 읽혔지만,
  실제 local Apply 뒤 macOS가 새 wallpaper mapping을 유지하지 않아 Native Lock을
  활성 상태로 전환할 수 없었다.
- 메뉴 막대 팝오버가 외부 클릭 뒤에도 남는 경우가 있었고, 기존 앱 비활성화 처리는
  별도 설정 창까지 함께 숨겼다.
- Native Lock이 활성 또는 복구 필요 상태인 채 macOS major version을 올리면, 새 OS에서
  write가 차단될 뿐 아니라 기존 transaction의 Restore도 같은 guard에 막힐 수 있다.

### 조치

- 일반 build/test와 Native Local compile/test를 macOS 15 및 26 runner matrix로
  전환했다. major release 호환성 job은 중복 실행을 피하면서 macOS 14 검증을 추가로
  유지한다. Native Local CI는 macOS 26에서도 앱을 실행하거나 system write를 하지 않고
  compile/test와 번들 격리만 확인한다.
- Native Local 앱의 제품명과 표시명을 `Hikari`로 변경했다. 로컬 빌드 스크립트는
  산출물을 `/Applications/Hikari.app`에 교체 설치하고 Launch Services와 Spotlight에
  명시적으로 등록해 검색 후 직접 실행할 수 있게 한다. bundle ID와 별도 저장소,
  CI의 compile/test-only 격리는 그대로 유지한다.
- Native Local의 설정, 환영 화면, 메뉴, 오류 안내와 system Aerial category에 남아 있던
  일반 앱 제품명을 `Hikari`로 분기했다. 당시 pre-Hikari 일반 빌드의 표기와 저장소 경로,
  bundle ID 및 transaction 식별자는 호환성을 위해 유지한다.
- 일반 wallpaper는 콘텐츠가 있는 동안 5초 간격으로 display topology, player 오류,
  다중 session drift를 함께 조정한다. Pause 중에도 topology 확인은 유지한다.
- 디스플레이 변경 복구는 WindowServer가 topology를 만드는 동안 초기 확인에서
  display membership와 geometry만 동기화하고, 최종 안정화 확인에서만 wallpaper
  surface를 한 번 재생성한다. 재생 중인 영상의 위치와 재생 의도도 보존한다.
- Space 변경의 초기 두 확인에서는 창의 all-Spaces 소속만 다시 확인하고, 최종 안정화
  확인에서만 재생 상태를 보존해 wallpaper 창과 `AVPlayerLayer`를 한 번 재생성한다.
- 일반 push/PR에서는 unit test를 실행·검증만 하고 Codecov에 업로드하지 않는다. 버전과
  일치하는 `vX.Y.Z` 태그에서만 별도 `release-coverage` job을 실행해 `HikariNative`
  scheme의 `HikariCoreTests`와 `HikariNativeLockTests` 전체를 macOS 15·26의 ARM64·Intel
  runner에서 실행하고, 각 결과를 `macos-15-arm64`·`macos-15-intel`·`macos-26-arm64`·
  `macos-26-intel` Codecov flag로 업로드한다. OS와 architecture 결과를 Codecov에서
  분리해 비교할 수 있고, 프로젝트 전체 coverage에도 반영된다.
- Native Local 직접 빌드는 compiler 도구, 소스·resource 입력, plist와 Hikari 버전의
  읽기 전용 preflight를 먼저 수행한다. macOS가 관리하는 `entries.json`과
  `Index.plist`는 bundle 입력으로 취급하지 않는다.
- Native Local은 active mapping을 5초마다 확인하고 drift가 있을 때만 user index를
  transaction 방식으로 조정한다. 새 choice의 원래 값은 exact path restore overlay에
  저장해 나중에 현재 display/Space topology를 보존하며 복원한다.
- active transaction이 있으면 앱 시작과 unlock 직후 `WallpaperAgent`를 한 번 재시작해
  다음 잠금 전에 system video renderer를 새로 구성한다. 주기 검사는 관리자 승인,
  privileged helper 또는 system manifest/media write를 실행하지 않는다.
- renderer refresh 예약은 debounced playback-state callback이 아니라 실제 distributed
  unlock notification에서 시작한다. playback policy의 debounce는 유지하고, refresh는
  기존처럼 unlock 뒤 2초 동안 기다린 뒤에만 실행하며 잠금 중에는 실행하지 않는다.
- 메뉴 막대 팝오버가 표시된 동안 외부 마우스 클릭을 감시해 닫되, 별도 설정 창을
  숨기던 app-deactivation 처리는 제거한다. 큰 설정 창은 빨간 닫기 버튼으로만 숨긴다.
- Native Lock의 미완료 transaction에는 설정 화면에서 macOS major 업데이트 전 Restore를
  요구하는 경고를 표시한다. 현재 major-version write guard는 유지한다.
- macOS 26에는 root-owned legacy catalog를 사용하지 않는 user Aerial transaction을
  추가했다. Hikari 영상과 PNG preview를 현재 사용자의 Aerial media store에 두고,
  schema version 1 manifest에 Hikari 전용 asset/category를 병합한다. user index에서는
  Lock Screen 경로인 `Linked` choice만 Hikari asset ID로 바꾸며 `Desktop`과 `Idle`은
  보존한다. Apply와 Restore는 원본 manifest/index bytes, hash, 단계별 journal 및
  선택적 외부 변경 보존을 사용한다. macOS 15 root helper 경로는 그대로 유지한다.

### 검증

- workflow YAML과 matrix 구성을 로컬에서 검증하고, push 뒤 macOS 15/26 ARM64·Intel 표준
  및 Native Local GitHub Actions 결과를 확인한다.
- `Hikari.app`의 앱 이름, 실행 파일, bundle ID, 설치 경로, ad-hoc 서명 및 Spotlight
  등록을 로컬 빌드와 Native Local CI 번들 검사에서 확인한다. macOS 26.6.1 로컬
  실행에서 일반·모양·Native 잠금·정보 탭의 제품명 표기가 `Hikari`이며, 같은 소스의
  macOS 13 일반 빌드 compilation condition도 통과했다.
- `swift build`와 Native Local 로컬 앱 빌드, macOS 13 standard 직접 컴파일 통과.
- 임시 user index에서 새 display choice 추가 → 자동 reconcile → 전체 asset ID 일치 →
  restore overlay로 새 display 원래 값과 기존 원래 값을 각각 복구하는 round trip 통과.
- 기존 v0.3.1 active journal에 새 optional 필드가 없는 상태로 새 앱을 실행해 record를
  읽고 `WallpaperAgent`/`WallpaperVideoExtension` PID가 교체되며 refresh 로그가 남는
  것을 확인했다.
- 실제 unlock notification이 먼저 renderer refresh를 예약하고, debounced state callback은
  notification이 없는 환경의 fallback으로만 같은 경로를 예약하는지 코드 검사를 수행한다.
- Space 복구 스케줄은 초기 확인 두 번과 최종 표면 재생성 한 번으로 분리된다. 실제
  Mission Control·새 데스크탑 반복 전환에서의 표시 복구는 수동 확인이 필요하다.
- 디스플레이 복구 정책과 모든 session의 playback position 복원 단위 테스트를 추가하고,
  전체 Xcode 환경의 `HikariNative` 72개 XCTest를 실패 없이 실행했다. 이 구성은
  `HikariCoreTests` 35개와 `HikariNativeLockTests` 37개를 포함한다.
- Native Local build script의 `zsh -n`, plist lint, Swift build 및 workflow YAML
  구문 검사를 통과했다. 실제 `/Applications` 설치와 privileged Native Apply는
  system-write guardrail에 따라 실행하지 않았다.
- macOS 26.6.1 실제 local Apply는 `wallpaperMappingRejected`로 실패했다. 즉시 Restore를
  실행해 Hikari system asset/category와 staged asset reference가 모두 제거되고 journal이
  `restored`로 끝난 것을 확인했다. 따라서 macOS 26 system write는 활성화하지 않는다.
  Native 설정의 Apply 버튼도 safety report가 `ready`가 아닌 동안 비활성화한다.
- 실제 잠금 화면의 영상 표시와 unlock 뒤 다음 잠금 재발 방지는 macOS 15에서만 수동 확인
  대상이며, macOS 26은 공식 catalog refresh/selection 경로가 확인될 때까지 차단한다.
- active·recoveryRequired·restored·없음의 transaction phase별 major-update Restore 경고
  조건을 Native Lock 단위 테스트로 검증한다.
- 격리된 임시 macOS 26 user Aerial store에서 Hikari Apply → 모든 `Linked` choice의
  asset ID 유지 → Desktop/Idle 원본 보존 → Restore 후 원본 manifest/index bytes 일치와
  staged media 삭제까지 확인했다. 실제 사용자 store에는 Hikari Apply를 실행하지
  않았다. 같은 store를 수정하는 다른 도구가 실행 중이면 먼저 해당 transaction을
  복원하거나 종료한 뒤 실제 Hikari lock → unlock → Restore 수동 검증을 수행한다.

## v0.3.1 — 2026-08-14

### 이슈와 영향

- v0.3.0의 ZIP digest 자체는 정확했지만 `.sha256` 안의 대상 이름이
  `dist/Hikari-macOS-portable.zip`이었다. 두 release asset을 같은 폴더에 받은 뒤
  README의 `shasum -a 256 -c` 명령을 실행하면 파일을 찾지 못해 실패했다.

### 원인 및 조치

- package job이 저장소 루트에서 `dist/...zip`을 hash해 그 상대 경로까지 checksum
  파일에 기록했다. `dist` 안에서 basename만 hash하도록 바꾸고, artifact를 업로드하기
  전에 CI가 생성된 checksum 파일로 ZIP을 다시 검증하는 gate를 추가했다.
- 이미 push한 `v0.3.0` 태그는 이동하거나 재사용하지 않고 `v0.3.1`로 후속 릴리스한다.

### 검증

- 실제 v0.3.0 release asset을 다운로드해 ZIP의 SHA-256 값은 asset digest와 같고,
  실패 원인이 checksum 내부의 `dist/` 경로임을 확인했다.
- v0.3.1 태그 CI에서 Debug/Release/XCTest, portable 격리, package 단계 자체 checksum,
  GitHub Release 다운로드 후 checksum을 다시 검증한다.

## v0.3.0 — 2026-08-14

### 이슈와 사용자 영향

- pre-Hikari app의 화면 보호기 방식은 시스템 잠금 단축키 직후 native Lock Screen에서
  임의 영상을 직접 재생할 수 없다.
- 기존 Native Local 타깃은 별도 bundle/storage/CI와 안전 상태 UI만 제공했고 실제
  적용·복원 경로가 없었다.
- MP4만 가정한 가져오기 경로와 로컬 수동 빌드의 누락된 앱 아이콘 때문에 MOV/M4V
  사용 및 실행본 식별이 불편했다.

### 원인 및 조치

- 일반 타깃은 기존 ScreenSaver.framework, 선택형 event tap, macOS 13 배포 범위를
  그대로 유지한다. Native Local은 macOS 15 전용 소스 빌드로 분리하고 시스템 소유
  `Control-Command-Q` 경로를 그대로 사용한다.
- Native Local에 user/root 양쪽의 hash 검증 백업, 단계별 journal, 조건부 rollback,
  선택적 외부 변경 보존, 명시적 복원을 구현했다. root 변경은 설치형 daemon이 아닌
  매 작업 관리자 승인을 요구하는 고정 인자 one-shot 도구만 사용한다. backup,
  journal, active marker 및 원자적 교체 파일은 파일과 상위 디렉터리까지 `fsync`한
  뒤 다음 단계로 진행한다.
- 실행 중인 `WallpaperAgent`가 새 user index를 덮어쓰는 실제 장비 race를 수정했다.
  에이전트를 먼저 정지한 상태에서 index를 교체하고 재시작 뒤 모든 choice의 asset
  ID가 유지되는지 검증한다. root transaction 동안 `idleassetsd`도 먼저 정지하고,
  종료 뒤 launchd가 새 manifest와 cache 상태로 재시작하게 한다.
- AVFoundation이 재생 가능한 MP4, MOV, M4V를 원본 확장자로 관리하고 Native 적용
  시 검증된 MOV로 export한다. 로컬 빌드 스크립트는 `.icns`, localization, helper,
  ad-hoc 서명 검증을 한 번에 구성한다.
- standard/native CI를 분리했다. Native workflow는 compile/test/번들 격리만 하고
  앱 실행, root 작업, artifact 업로드 또는 release를 하지 않는다.

### 검증

- Command Line Tools 환경에서 `swift build`, `xcodegen generate`, workflow YAML
  parsing, macOS 13 standard compilation condition, macOS 15 Native compilation
  condition을 통과했다.
- `scripts/build-native-local.sh` 산출물에서 앱 아이콘, embedded one-shot tool,
  ad-hoc signature를 확인했다.
- 임시 system/user 경로를 사용한 apply → 외부 manifest 변경 보존 → restore 수동
  round trip이 원본 index/manifest 복원과 active marker 제거를 통과했다.
- 실제 macOS 15.7.9 장비에서 영상·미리보기 hash와 system manifest 등록을 확인했고,
  `idleassetsd` DB 인덱싱 완료 뒤 에이전트를 재시작해 1/5/10/20/30/40초 시점에
  12개 display/Space/Desktop/Idle choice가 동일 asset ID를 유지하는 것을 확인했다.
  복원 뒤에는 12개 choice가 적용 전 asset ID로 돌아가고,
  Hikari system asset/category, root-owned 영상·미리보기, user active marker가 제거되며
  user journal이 `restored`로 끝나는 것도 확인했다.
- 전체 XCTest와 Xcode Debug/Release 번들 검사는 PR의 standard/native macOS 15 CI
  결과로 최종 확인한다.

### 남은 제약

- Native system write는 확인된 macOS 15, manifest schema version 1에서만 활성화된다.
- 당시 Native Local은 소스 전용이며 GitHub release artifact나 앱 내 업데이트로 배포하지
  않았다. 현재 Hikari ad-hoc release channel은 일반 Portable 앱과 분리된다.
- 다중 디스플레이·장시간 sleep/wake 실제 검증은 Git에서 제외된
  `.personal/MULTI_DISPLAY_SLEEP_WAKE_VALIDATION.md` 절차로 계속 수행한다.

## v0.2.11 — 2026-08-13

### 이슈

- 메뉴 막대에서 설정을 연 뒤 다른 앱 창이나 바탕화면을 클릭해도 설정 창이 계속 남아 있었다.
- 여러 디스플레이에서 사용한 뒤 잠자기에서 복귀하면, 화면 구성은 그대로인데 Hikari 배경이 검은 화면으로 남을 수 있었다.

### 원인 및 조치

- 설정 창은 닫기 버튼만 숨기도록 처리돼 있었고, Hikari가 비활성화될 때 숨기는 처리가 없었다. 앱 비활성화 시 설정 창만 숨기며, 파일 선택 시트 등 Hikari 소유 창은 정상적으로 유지한다.
- v0.1.15의 다중 디스플레이 토폴로지 최적화가 화면 구성에 변화가 없으면 기존 창과 `AVPlayerLayer`를 재사용했다. wake 뒤 WindowServer가 해당 레이어 표면을 잃으면 이 경로로는 복구되지 않는다. 화면 복구 알림마다 모든 배경 세션을 재생 상태, 음소거, 현재 콘텐츠를 보존한 채 다시 만든다.

### 검증

- macOS CI에서 Debug/Release 빌드, 코어 단위 테스트, 내장 `.saver` 번들 검사를 통과시킨다.
- 실제 장비에서 설정을 열고 Finder·바탕화면을 클릭해 설정 창이 숨겨지는지 확인한다.
- 두 대 이상 디스플레이 연결 상태에서 잠자기·복귀를 반복해 각 디스플레이가 영상으로 복구되는지 확인한다.

## v0.2.10 — 2026-08-11

### 이슈

- v0.2.9가 설치되고 권한도 모두 허용됐지만, 내장 키보드의 `Control` + `Command` + `Q`가 여전히 Hikari에 도달하지 않았다.

### 원인 및 조치

- 세션 단계 event tap은 macOS 표준 잠금 단축키가 시스템에 소비된 뒤에 실행될 수 있다.
- HID 단계 event tap을 우선 사용하고, 지원되지 않는 환경에서는 기존 세션 탭으로 폴백한다.
- event tap 생성 실패·활성화·실제 단축키 수신을 `com.hodadako.Hikari/LockShortcut` unified log에 기록한다.

### 검증 계획

- macOS CI 빌드·테스트·릴리스 패키징을 통과시킨다.
- v0.2.10 설치 후 내장 키보드 단축키를 누르고 unified log에서 수신을 확인한다.

### 실제 장비 권한 확인

- 초기에는 현재 프로세스의 Accessibility만 허용되고 Input Monitoring은 미허용이었다.
  이 경우 기본 macOS 잠금이 실행된다.
- 권한을 재부여하고 Hikari를 재실행한 뒤 두 런타임 권한 API가 모두 허용 상태이며,
  전역 event tap 생성 로그가 남는 것을 확인했다.

## v0.2.9 — 2026-08-11

### 이슈

- v0.2.8에서 Accessibility와 Input Monitoring이 모두 시스템 설정에서 허용된 상태인데도 내장 키보드의 Hikari 잠금 단축키가 동작하지 않았다.

### 원인 및 조치

- v0.2.8은 `CGPreflightListenEventAccess()`가 false이면 `CGEvent.tapCreate`를 시도하지 않았다. 이 사전 판정은 TCC 설정 화면의 현재 상태보다 늦게 갱신될 수 있다.
- v0.2.9는 Accessibility만 확인한 뒤 CoreGraphics의 실제 event tap 생성 결과를 사용한다. Input Monitoring 권한 요청과 안내는 유지한다.
- 화면 보호기 설치 갱신 뒤 Hikari가 선택된 상태라면, 이전 `legacyScreenSaver` 호스트를 종료해 다음 실행이 새 `.saver`를 사용하도록 한다.

### 검증 계획

- macOS CI 빌드·테스트와 릴리스 패키징을 통과시킨다.
- 실제 장비에서 내장 키보드 `Control` + `Command` + `Q`로 event tap과 화면 보호기 실행을 확인한다.

## v0.2.8 — 2026-08-11

### 이슈

- `Control` + `Command` + `Q` Hikari 잠금 단축키가 일부 macOS 15 환경에서 동작하지 않았다.

### 조치 및 검증

- 전역 키보드 이벤트 감시에 필요한 **손쉬운 사용(Accessibility)** 및 **입력 모니터링(Input Monitoring)** 권한을 함께 점검하고, 부족하면 시스템 권한 요청을 하도록 수정했다.
- 설정 화면에 필요한 두 권한을 명시하고, 단축키를 켤 때 두 권한을 안내한다.
- 문자열 파일 검사와 코어 릴리스 타입 검사 통과. 태그 CI의 메타데이터·빌드·테스트 단계 통과; 패키지 아티팩트 단계는 기록 시점에 진행 중이었다.

### 남은 확인 사항

- 업데이트 뒤 설정에서 단축키를 껐다가 다시 켜고, Hikari에 두 권한을 모두 부여한 뒤 재실행하여 실제 단축키를 확인한다.
- Karabiner 등 다른 전역 단축키 도구가 같은 조합을 가로채는지 확인한다. 실제 확인에서 Q 조합을 가로채는 규칙은 없었지만, 외장 키보드의 Command/Option 교환 때문에 물리 키 조합이 달라질 수 있었다.

## v0.2.7 — 2026-08-11

### 이슈

- 앱의 업데이트 확인이 실패했다.

### 원인 및 조치

- GitHub Release JSON을 해석할 때 `convertFromSnakeCase`를 적용하면서, 이미 snake_case로 지정한 `CodingKeys`와 충돌해 `tag_name`을 찾지 못했다.
- 키 변환 전략을 제거하고 실제 `v0.2.6` 릴리스 응답을 정상 해석하는 것으로 확인했다.

### 검증

- 태그 CI의 메타데이터, 빌드, 테스트, 릴리스 패키징 성공.

## v0.2.6 — 2026-08-11

### 이슈

- v0.2.5에서 화면 보호기 컨테이너의 비디오를 강제로 앱 루트에서 열고 즉시 재생하도록 바꾼 뒤, Hikari 잠금 화면 재생이 회귀했다.

### 조치

- 화면 보호기 프로세스에서는 원래의 컨테이너 기본 경로와 일반 `play()` 동작으로 복원했다.

### 검증

- 태그 CI의 메타데이터, 빌드, 테스트, 릴리스 패키징 성공.

## v0.2.5 — 2026-08-11

### 이슈

- 설정 창을 닫으면 메뉴 막대 앱이 같이 종료된 것처럼 보였다.
- 잠금 후 복귀 시 비디오 재생 상태가 복구되지 않을 수 있었다.
- 메뉴 막대 아이콘의 반짝임 위치 조정이 필요했다.

### 조치

- 설정 창 닫기를 앱 종료가 아닌 창 숨김으로 처리했다.
- 잠금 복귀 시 화면 보호기 실행 상태를 해제하고 재생 복구를 예약했다.
- 기존 아이콘 크기를 유지한 채 반짝임 위치만 소폭 위로 조정했다.

### 검증

- 태그 CI의 메타데이터, 빌드, 테스트, 릴리스 패키징 성공.
