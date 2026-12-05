# XCUITest-Plan — Core Diagnostics (noch nicht verdrahtet)

Es existiert **kein** `ScooterCheckUITests`-Target im Xcode-Projekt. Szenarien sind verbindlich für die nächste Mac-CI-Erweiterung; hier nicht als bestanden zu werten.

## Simulator (Mock / ohne Hardware)

1. App-Start → Login-Gate oder Home-Landing  
2. Login (Fixture-User) / Admin-Login  
3. Tabs: Home → Prüfen → Akten → Mehr  
4. Mehr → Einstellungen; Admin sieht Administration  
5. Prüfen-Hub sichtbar; Finden-Tab abwesend  
6. Offline-Banner / Serverfehler-Text (Mock)  
7. Logout → Session weg → Neustart ohne Auto-Admin  

## Simulator + BLE-Fixtures (autorisierte Mocks)

8. Bluetooth-Suchoberfläche (Prüfen aktiv)  
9. Verbundenes Fahrzeug → Live/Gerät/Daten/Analyse/Details  
10. Ergebnisansicht + Speichern  
11. Akte öffnen + Export-Sheet  
12. Trennen → zurück Home  
13. Unerwarteter Disconnect → Interrupt-Banner  

## Echte Hardware (separat ausweisen)

14. Ninebot/Xiaomi ENC2 Handshake  
15. Datenvollständigkeit SN/FW/Region/Batterie  
16. Abbruch mitten in Auslese  
17. Wiederverbindung  

**Regel:** Hardware nie als „bestanden“ markieren, wenn nicht gelaufen.
