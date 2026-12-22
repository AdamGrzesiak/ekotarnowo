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

Nie trzeba wydawać nowej wersji aplikacji w sklepie. Wystarczy zaktualizować `hosting/schedule.json` i wdrożyć katalog `hosting/` na Cloud Run:

### Krok 1: Zaktualizuj daty i podbij wersję `schedule.json`
1. Zmień daty w `hosting/schedule.json` (np. na nowy rok `2027` w tabelach `t1Mixed`, `t2Segregated`, `t2Bio`, `t2Trees`, `t3Bulky`).
2. Zwaliduj poprawność wszystkich dat i podbij numer wersji (opcjonalnie z komunikatem dla mieszkańców):
```bash
python3 tools/generate_schedule_json.py \
  --input hosting/schedule.json \
  --output hosting/schedule.json \
  --bump-version 2027.1 \
  --year 2027 \
  --announce-title "Nowy harmonogram 2027" \
  --announce-body "Zaktualizowano terminy odbioru odpadów na 2027 rok." \
  --announce-severity info \
  --announce-expires 2027-01-31
```
*(Sama walidacja bez zmian: `python3 tools/generate_schedule_json.py --validate hosting/schedule.json`)*

### Krok 2: Wdróż nowy `schedule.json` na hosting Cloud Run
```bash
cd hosting
CLOUDSDK_CORE_INTERACTIVE_UX_STYLE=OFF gcloud alpha run deploy ekotarnowo-ota \
  --project=resonant-heuristic-stpdm \
  --source . --no-build --base-image=nodejs22 --run-upload \
  --region=europe-west2 --allow-unauthenticated \
  --max=1 --no-cpu-boost --labels=managed-by=antigravity --quiet
```
Po ok. 15 sekundach nowa wersja pojawi się pod `https://ekotarnowo.cloud.run/schedule.json`, a wszystkie zainstalowane aplikacje pobiorą ją automatycznie (w tle co 12h lub od razu po kliknięciu **Więcej → Sprawdź aktualizacje harmonogramu**).

## Testy
```bash
flutter analyze
flutter test
```
