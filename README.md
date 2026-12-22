# EkoTarnowo – Harmonogram odbioru odpadów 2026 (Flutter)

Mobilna aplikacja (Android / iOS) wyświetlająca oficjalny harmonogram odbioru odpadów **TP-KOM** dla nieruchomości zamieszkałych w **Gminie Tarnowo Podgórne**.

- **Hosting OTA (live):** https://ekotarnowo.cloud.run
- **Plik harmonogramu JSON:** https://ekotarnowo.cloud.run/schedule.json

## Najważniejsze funkcje
- **Jednorazowa konfiguracja przy pierwszym uruchomieniu** – 3-krokowy kreator (powitanie → wybór miejscowości lub jednej ze 107 ulic Tarnowa Podgórnego → konfiguracja przypomnień), zapisywany lokalnie w `SharedPreferences`.
- **Pełne dane TP-KOM 2026** – odpady niesegregowane, segregowane, **BIO** (żółte terminy), **choinki świąteczne** (niebieskie terminy) oraz **wielkogabarytowe i RTV/AGD**, w tym automatyczne scalanie 21 ulic Tarnowa Podgórnego z różnymi grupami dla zmieszanych i segregowanych.
- **Konfigurowalne powiadomienia lokalne** (`flutter_local_notifications` + `timezone` dla `Europe/Warsaw`):
  - wyprzedzenie: w dniu odbioru, 1, 2, 3 lub 7 dni wcześniej + dowolna godzina,
  - częstotliwość powtarzania: jednorazowo, co 2 / 3 / 6 godzin (1–5× z ciszą nocną 22:00–06:00) lub codziennie do dnia odbioru,
  - opcjonalny poranny alert w dniu odbioru (domyślnie `06:15` przed godz. `7:00`),
  - niezależne przełączniki dla każdej frakcji, podgląd kolejki i przycisk **Test**.
- **Widget na ekran główny** (`home_widget`):
  - natywny widget Android (`EkoTarnowoWidgetProvider.kt` + `eko_tarnowo_widget.xml`) z przyciskiem przypięcia z aplikacji,
  - rozszerzenie iOS WidgetKit (`ios/EkoTarnowoWidget/EkoTarnowoWidget.swift`),
  - studio podglądu w zakładce **Więcej**.
- **Zdalne aktualizacje harmonogramu (OTA) i odświeżanie w tle (`workmanager`)** – aplikacja pobiera `https://ekotarnowo.cloud.run/schedule.json` automatycznie co 12 godzin, aktualizuje widget, przeplanowuje powiadomienia i potrafi wyświetlać banery z komunikatami TP-KOM.

---

## Jak włączyć aplikację

Wymagane narzędzie: [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.x).

```bash
git clone https://github.com/AdamGrzesiak/ekotarnowo.git
cd ekotarnowo
flutter pub get
```

### 1. Uruchomienie na telefonie Android (przez USB)
1. Włącz **Opcje programisty** i **Debugowanie USB** na telefonie Android, a następnie podłącz go kablem USB.
2. Uruchom:
```bash
flutter run
```

### 2. Wygenerowanie pliku instalacyjnego `.apk` (do wysłania na dowolny Android)
```bash
flutter build apk --release
```
Gotowy plik znajdziesz w `build/app/outputs/flutter-apk/app-release.apk`.

### 3. Szybki podgląd w przeglądarce
```bash
flutter run -d chrome
```

### 4. Uruchomienie na iPhonie (macOS + Xcode) i konfiguracja widgetu iOS
1. Otwórz `ios/Runner.xcworkspace` w Xcode i uruchom na iPhonie (`flutter run`).
2. Aby włączyć widget iOS, dodaj nowy target **Widget Extension** o nazwie `EkoTarnowoWidget`, skopiuj do niego plik `ios/EkoTarnowoWidget/EkoTarnowoWidget.swift` oraz włącz **App Groups** (`group.pl.tarnowopodgorne.ekotarnowo`) dla obu targetów (`Runner` i `EkoTarnowoWidget`).

---

## Jak zaktualizować harmonogram u wszystkich użytkowników (OTA)

Nie trzeba wydawać nowej wersji aplikacji w sklepie ani ręcznie edytować plików JSON.

### Sposób 1 (zalecany): Panel WWW na `https://ekotarnowo.cloud.run`
1. Wejdź na **https://ekotarnowo.cloud.run** i kliknij **Zaloguj przez Google** (konto administratora).
2. Wklej link do nowej strony HTML z harmonogramem ze strony **tp-kom.pl** (np. na rok 2027).
3. Kliknij **Konwertuj HTML → JSON** — serwer automatycznie pobierze stronę TP-KOM, sparsuje wszystkie tabele (niesegregowane, segregowane, BIO z żółtych podświetleń, choinki z niebieskich podświetleń oraz gabaryty), sprawdzi poprawność dat i pokaże podsumowanie zmian.
4. Opcjonalnie dodaj komunikat dla mieszkańców (np. „Nowy harmonogram 2027”) i kliknij **Opublikuj nowy harmonogram** (możesz też pobrać gotowy plik `schedule.json`).
5. Nowy harmonogram zapisuje się w Firestore i natychmiast zaczyna być serwowany pod `https://ekotarnowo.cloud.run/schedule.json`. Wszystkie aplikacje EkoTarnowo pobiorą go automatycznie (w tle co 12h lub od razu po kliknięciu **Więcej → Sprawdź aktualizacje harmonogramu**).

### Sposób 2 (awaryjny CLI): Ręczna walidacja i deploy
Jeśli chcesz zwalidować lub zmodyfikować lokalny `hosting/schedule.json`:
```bash
python3 tools/generate_schedule_json.py --validate hosting/schedule.json
```

## Testy
```bash
flutter analyze
flutter test
node --test hosting/test/converter.test.js
```
