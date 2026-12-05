# RobloxSS (고속판)
로블록스 스크린셰어용 PC 검사 스크립트. 기본 모드는 5분 이내를 목표로 후보만 심층 분석합니다.

## 실행 (관리자 PowerShell)
```powershell
& ([scriptblock]::Create((irm "https://raw.githubusercontent.com/<아이디>/<레포>/main/RobloxSS.ps1")))
```
옵션: `-Days 14` `-Full`(Program Files/Windows까지 전수, 느림) `-Usn` `-SkipBrowser` `-HashUrl <URL>` `-MaxDeep 4000`

결과: 바탕화면 `RobloxSS_날짜` 폴더 (report.txt, suspicious_files.csv, system_findings.csv)
