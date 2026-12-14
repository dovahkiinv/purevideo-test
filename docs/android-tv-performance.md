# Profil wydajności Android TV (Android 9 / Sony Bravia)

## Co zostało zmienione

Aplikacja wykrywa tryb TV natywnie i pobiera API Androida, całkowitą pamięć RAM oraz rozmiar ekranu. `TvPerformance.lite` włącza się dla telewizora z Androidem API 28 lub niższym, urządzenia oznaczonego przez system jako low-RAM albo TV z maks. 3 GB RAM. Nie zależy od marki ani przekątnej.

W trybie Lite:

- karta pozostaje tej samej szerokości podczas ruchu lewo/prawo; tekst tytułu jest w stopce rzędu zamiast poszerzać kartę i przeliczać sąsiadów;
- fokus aktualizuje kartę i stopkę, nie przebudowuje całego rzędu; przewijanie poziome rusza dopiero, gdy zaznaczenie dojdzie do krawędzi ekranu;
- widoczny element nie jest ponownie przewijany do pozycji wyrównania przy każdym fokusie;
- zmniejszony jest zapas kart poza ekranem, rozdzielczość dekodowania plakatów, równoległe pobieranie oraz limity cache;
- billboard ma jeden prosty overlay zamiast kilku gradientów i cienia, a logo plakatu jest rysowane tylko na wybranej karcie;
- Filmweb odczekuje dłużej po ostatnim ruchu pilota, a jego wynik przebudowuje tylko odpowiadający tytuł;
- mpv otrzymuje mniejsze bufory. Przy słabym łączu może to oznaczać częstsze buforowanie — to kompromis RAM kontra zapas sieciowy.

Nowsze urządzenia i telefony zachowują dotychczasowe limity/animacje.

## Profil do testu

**Profil docelowy:** Android TV 9 (API 28), 4 rdzenie ARM klasy A53, 2 GB RAM, ekran 4K. To profil obciążeniowy, a nie deklaracja konkretnego SoC: modele Bravia różnią się układem i ilością pamięci. Tryb Lite powinien włączyć się automatycznie na API 28.

Przekątnej 55 cali nie da się zasymulować w emulatorze i nie zmienia ona kosztu Fluttera. Ważne są rozdzielczość/DPI zwracane przez system i wydajność GPU. Na Bravii sprawdź rzeczywiste wartości poleceniami z sekcji „Pomiar na urządzeniu”. Jeśli aplikacja działa w 1920×1080, wymuszenie 3840×2160 w emulatorze będzie dodatkowym, cięższym testem, a nie wierną kopią zachowania TV.

### Emulator Android Studio

1. W Device Manager utwórz **Android TV** z obrazem **API 28 / Android 9**, jeśli obraz TV dla API 28 jest dostępny w zainstalowanym SDK.
2. Ustaw RAM emulatora na **2048 MB** i CPU na **4 rdzenie**. Dla testu cięższego GPU wybierz ekran **3840×2160**; do porównania z typowym UI Bravii zacznij od **1920×1080**.
3. Uruchom build profilowy (nie debugowy):

   ```sh
   flutter pub get
   flutter run --profile -d <emulator-id>
   ```

4. W Home ustaw fokus na plakacie i wykonaj 30–60 ruchów w prawo, następnie w lewo; powtórz po wejściu w kilka różnych rzędów. Zapisuj wyniki z DevTools Performance view (UI/raster frame chart) i z `dumpsys gfxinfo`.

Emulator software-rendered nie odwzoruje dokładnie Mali/MediaTek Sony. Ostateczny test należy wykonać na konkretnej Bravii.

## Pomiar na fizycznym TV przez ADB

Połącz komputer z TV przez ADB, włącz debugowanie USB/sieciowe i zbuduj wersję profile/release. Skrypt z repozytorium odczytuje profil urządzenia, wysyła serię 30× DPAD_RIGHT i 30× DPAD_LEFT oraz zapisuje `gfxinfo`, RAM, CPU i log Fluttera:

```sh
flutter run --profile -d <serial>
# Ustaw fokus na karcie w rzędzie Home, następnie w drugim terminalu:
./tool/android_tv_perf_check.sh
```

Opcjonalnie wskaż urządzenie zmienną `ANDROID_SERIAL` i katalog wynikowy jako pierwszy argument:

```sh
ANDROID_SERIAL=<serial> ./tool/android_tv_perf_check.sh results/bravia-api28
```

W logcat aplikacja wypisuje `TV profile: sdk=..., ram=..., display=..., lite=...`. Zweryfikuj, że `sdk=28` i `lite=true`.

Przy ręcznym pomiarze można też użyć:

```sh
adb shell getprop ro.build.version.sdk
adb shell getprop ro.product.model
adb shell wm size
adb shell wm density
adb shell cat /proc/meminfo | grep MemTotal
adb shell dumpsys gfxinfo io.github.majusss.purevideo reset
# Po ruchach pilotem:
adb shell dumpsys gfxinfo io.github.majusss.purevideo framestats
adb shell dumpsys meminfo io.github.majusss.purevideo
```

Porównuj te same ekran, liczbę ruchów i źródło plakatów przed/po. Szukaj długich klatek UI/raster (cel: większość <16,7 ms przy 60 Hz) oraz skoków pamięci i GC. Test sieciowo-medialny wykonuj osobno od samej nawigacji.

## Ograniczenie tej sesji

Sandbox repozytorium nie udostępnia Android SDK, `adb`, emulatora ani KVM, więc nie uruchomiono prawdziwego Android TV/Bravii i nie podaję fikcyjnych wyników FPS. Zmienione pliki Dart przeszły parsowanie/formatowanie; `dart analyze` dla `DeviceUtils`, `TvPerformance` i `TvFocusable` zwróciło „No issues found”. Pełna analiza projektu nie zakończyła się w limicie czasu/pamięci środowiska. Skrypt powyżej pozwala zebrać pomiary rzeczywistego urządzenia.
