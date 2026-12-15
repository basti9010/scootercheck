# TestFlight-Release per Anfrage

Ein interner TestFlight-Build startet, sobald eine Änderung an
`release/testflight-request.json` auf `main` landet. Der Workflow
`.github/workflows/testflight-release-request.yml` baut genau diesen Commit,
signiert ihn (Match readonly), prüft das IPA und lädt es nur an interne
TestFlight-Gruppen hoch.

## Ablauf

1. Claude legt im Chat einen PR an, der `release/testflight-request.json` ändert.
2. Bastian gibt den Release im Claude-Chat frei.
3. Erst dann merged Claude den PR. Der Merge startet Build und Upload.
4. Claude verfolgt den Lauf und meldet das Ergebnis im Chat.

Ohne Freigabe im Chat wird kein Anfrage-PR gemergt.

## Format

```json
{
  "build_number": 912,
  "changelog": "Was in diesem Build neu ist.",
  "internal_groups": "TE"
}
```

- `build_number`: ganze Zahl, größer als der letzte TestFlight-Build.
- `changelog`: Pflicht, höchstens 4000 Zeichen.
- `internal_groups`: optional, Standard `TE`. Externe Tester sind ausgeschlossen.
