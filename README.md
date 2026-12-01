# KriZygisk 한국어 빌드

이 브랜치(`korean`)에는 [krilikd-factory/KriZygisk](https://github.com/krilikd-factory/KriZygisk)에
한국어를 자동으로 추가하는 도구만 들어 있습니다. 원본 소스는 여기에 복사하지 않고, 빌드할 때마다
원본 저장소에서 바로 받아옵니다. 그래서 `master`를 원본과 동기화(Sync fork)해도 이 브랜치는 영향을 받지 않습니다.

## 동작 방식

`.github/workflows/korean-build.yml`이 매일 한 번(한국 시간 새벽 4시 23분) 실행됩니다.

1. 원본 저장소의 최신 **릴리스**를 확인합니다. 이미 한국어 빌드가 있으면 아무것도 하지 않습니다.
2. 새 릴리스가 있으면 그 소스를 받아 `apply_korean.py`로 한국어를 추가합니다.
   - WebUI 언어 메뉴에 **한국어** 추가, 시스템 언어가 한국어면 자동 선택
   - 버전 이름 뒤에 `-ko` (예: `v2.7-ko`)
   - `module.prop`의 업데이트 주소를 이 저장소의 `update.json`으로 변경
3. 모듈 ZIP을 빌드해 이 저장소의 릴리스(`v2.7-ko` 등)로 올리고, `update.json`을 갱신합니다.

여기서 받은 ZIP을 한 번 설치하면, 이후 루트 매니저(KernelSU/APatch/Magisk)의 모듈 업데이트도
한국어 빌드를 받아옵니다.

## 번역

`ko.json`에는 키마다 영어 원문과 한국어 번역이 함께 들어 있습니다. 원본에서 문구가 새로 생기거나 바뀌면:

- 저장소 시크릿 `ANTHROPIC_API_KEY`가 있으면 Claude API로 자동 번역하고 `ko.json`에 저장합니다.
- 없으면 예전 번역이나 영어 원문을 그대로 쓰고, 빠진 키를 실행 요약(Summary)에 표시합니다.
  `ko.json`을 직접 고쳐도 됩니다.

## 직접 실행

Actions → **Korean build** → Run workflow

- `ref`를 비우면 원본의 최신 릴리스를 빌드합니다.
- `ref`에 `master`를 넣으면 아직 릴리스되지 않은 최신 원본을 시험판(pre-release)으로 빌드합니다.
  이 시험판은 `update.json`을 바꾸지 않습니다.
- `force`를 켜면 이미 있는 빌드를 다시 만듭니다.

로컬에서 소스에 한국어만 넣으려면:

```sh
python3 apply_korean.py <KriZygisk 소스 경로>
```
