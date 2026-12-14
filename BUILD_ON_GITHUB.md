# Jak wysłać poprawki i zbudować APK

Ta paczka zawiera tylko zmienione pliki. Rozpakuj ją do katalogu lokalnego klona repozytorium `purevideo`, zachowując strukturę katalogów.

```bash
unzip -o purevideo-tv-performance.zip -d /ścieżka/do/purevideo
cd /ścieżka/do/purevideo
git status --short
git switch -c tv-performance
git add android/app/src/main/kotlin/io/github/majusss/purevideo/MainActivity.kt docs/android-tv-performance.md lib/core/services/poster_cache_service.dart lib/core/services/tv_preview_service.dart lib/core/utils/device_utils.dart lib/core/utils/tv_performance.dart lib/main.dart lib/presentation/global/widgets/poster_image.dart lib/presentation/global/widgets/tv_focusable.dart lib/presentation/movies/screens/home_screen.dart lib/presentation/movies/widgets/tv_expandable_movie_row.dart lib/presentation/player/bloc/player_bloc.dart lib/presentation/search/screens/search_screen.dart tool/android_tv_perf_check.sh
git commit -m "Improve Android TV performance"
git push -u origin tv-performance
```

Jeśli `git push` prosi o logowanie, zaloguj się lokalnie przez GitHub CLI (`gh auth login`) lub menedżer poświadczeń Git. Nie wklejaj tokena ani hasła do czatu.

## Uruchomienie builda

Repozytorium ma workflow `.github/workflows/build-apk.yml`, który buduje APK na Flutterze 3.32.6 i Javie 17. Automatyczny build uruchamia się po pushu na `master` lub `main` — np. po zaakceptowaniu i scaleniu pull requesta. Można też otworzyć GitHub → **Actions** → **Build PureVideo APK** → **Run workflow** i wybrać gałąź, jeżeli GitHub pokazuje ją w selektorze.

Po zakończeniu wybierz uruchomienie workflow i pobierz artifact **PureVideo-Fixed-APK**. Workflow przygotowuje też zależności `serious_python`, więc jest prostszą ścieżką niż lokalne budowanie.

## Ważne: podpis APK

Obecny workflow repozytorium generuje testowy klucz podpisujący w samym pliku workflow. Nadaje się to najwyżej do prywatnego testu na urządzeniu. Nie używaj takiego APK do publikacji w Google Play ani jako stałego klucza aktualizacji. Do produkcji utwórz własny keystore, przechowuj go jako GitHub Actions Secret i zmień workflow tak, by nie zapisywał klucza ani haseł w repozytorium.
