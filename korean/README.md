# 한국어 유지 도구

이 포크의 `master` = 원본(krilikd-factory/KriZygisk) + 한국어입니다.

- `.github/workflows/korean-sync.yml`: 매일 05:41(KST)에 원본을 병합합니다. 충돌이 나면 원본 파일을 그대로
  받은 뒤 한국어를 다시 넣고, WebUI 테스트가 통과하면 `master`에 올린 다음 CI 빌드를 시작합니다.
  Actions → **Korean sync** → Run workflow로 바로 실행할 수도 있습니다.
- `sync.sh`: 위 병합 과정(로컬에서도 실행 가능).
- `apply_korean.py`: 원본 소스에 한국어 번역, 언어 메뉴, 자동 감지, 테스트, 문서를 추가합니다.
- `ko.json`: 키마다 영어 원문과 한국어 번역. 원본 문구가 새로 생기거나 바뀌면 저장소 시크릿
  `ANTHROPIC_API_KEY`가 있을 때 자동 번역하고, 없으면 영어(또는 예전 번역)를 쓰며 실행 요약에 표시합니다.

원본 파일을 그대로 받아오는 방식이므로, 한국어 외의 수정은 `master`에 직접 하지 말고 이 도구에 넣어야 유지됩니다.
