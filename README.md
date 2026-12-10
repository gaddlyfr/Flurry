<p align="center">
  <img src="docs/logo.png" width="160" alt="Logo Flurry">
</p>

<h1 align="center">Flurry</h1>

<p align="center">
  Gdy za oknem pada śnieg — pada też na Twoim ekranie. Gdy pada deszcz — deszcz.<br>
  macOS 14+ · Apple Silicon i Intel · działa w pasku menu
</p>

> Dawniej **MacSky** (a jeszcze wcześniej **Za Oknem**). Po instalacji Flurry przenosi miasto i ustawienia automatycznie — starą aplikację możesz usunąć.

---

## Co robi

Flurry co 15 minut sprawdza pogodę w Twoim mieście i pokazuje ją na ekranie, nad oknami. Efekty nie blokują klikania — wszystkie kliknięcia przechodzą przez nie.

| Za oknem | Na ekranie |
|---|---|
| ❄️ Śnieg / śnieżyca | Płatki w dwóch warstwach (głębia); im mocniej sypie, tym gęściej |
| 🌧️ Deszcz / mżawka / ulewa | Krople, gęstość zależna od opadu w mm/h |
| ⛈️ Burza | Ulewa i błyski |
| 🌫️ Mgła | Delikatne, przesuwające się obłoki |
| ☀️ ☁️ Bez opadów | Nic — ekran czysty |

- **Prognoza na najbliższe godziny:** w okienku z paska menu zapowiedź typu „Za ~2 h zacznie padać śnieg” i pasek z temperaturą i szansą opadu na 6 godzin.
- **Pory roku:** jesienią przy wietrze lecą liście, a w słoneczny dzień pojawiają się delikatne refleksy światła (można wyłączyć).
- **Aktualizacje i język:** raz dziennie sprawdza na GitHubie, czy jest nowa wersja, a przycisk **Zainstaluj** podmienia aplikację jednym kliknięciem (stara trafia do Kosza; sprawdzanie można wyłączyć); interfejs po polsku i po angielsku.
- **Wiatr przechyla opady:** wiatr z zachodu znosi krople i płatki w prawo, ze wschodu w lewo, a im mocniej wieje, tym bardziej ukośnie.
- **W pasku menu** widać ikonę pogody i temperaturę. Po kliknięciu: szczegóły, włącznik efektów, intensywność, widoczność i **podgląd** każdego efektu (❄️ 🌧️ ⛈️ 🌫️), nawet gdy nie pada.
- **Oszczędzanie energii:**
  - cząsteczki liczy Core Animation na GPU, nie procesor,
  - efekty zatrzymują się w trybie niskiego zużycia energii i gdy ekran śpi,
  - opcjonalnie także na baterii,
  - domyślnie nie pokazują się nad aplikacjami na pełnym ekranie (filmy, gry).

## Prywatność

- Lokalizacji **nie** wykrywamy. Wpisujesz miasto raz, sam.
- Dane pogodowe pochodzą z [Open-Meteo](https://open-meteo.com) (darmowe, bez konta i bez klucza). Do serwisu trafia tylko nazwa wyszukiwanego miasta i jego współrzędne, zaokrąglone do ~1 km.
- Bez telemetrii. Aplikacja łączy się wyłącznie z Open-Meteo (pogoda) i z GitHubem (raz dziennie sprawdza, czy jest nowa wersja — można wyłączyć).

## Instalacja

### Sposób 1: skrypt instalacyjny (zalecany)

Wymaga **Xcode** (z App Store) i [Homebrew](https://brew.sh) (skrypt sam doinstaluje XcodeGen).

```bash
git clone https://github.com/gaddlyfr/Flurry.git
cd Flurry
./scripts/install.sh
```

### Sposób 2: gotowa aplikacja z Releases

1. Pobierz `Flurry-<wersja>.zip` z [**Releases**](https://github.com/gaddlyfr/Flurry/releases/latest), rozpakuj i przeciągnij `Flurry.app` do **Aplikacji**.
2. Aplikacja nie jest notaryzowana przez Apple, więc przy pierwszym uruchomieniu macOS ją zablokuje. Otwórz **Ustawienia systemowe → Prywatność i ochrona**, przewiń do sekcji **Ochrona** i kliknij **„Otwórz mimo to”**. Albo w Terminalu:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Flurry.app
   ```

### Sposób 3: ręczne budowanie

```bash
brew install xcodegen
xcodegen generate
xcodebuild -scheme Flurry -configuration Debug build
open build/Debug/Flurry.app
```

Testy: `xcodebuild -scheme Flurry test` albo `./scripts/check.sh`.

## Pierwsze uruchomienie

1. Kliknij ikonę pogody w pasku menu.
2. Wpisz swoje miasto i wybierz je z listy.
3. Gotowe. Jeśli teraz nie pada, kliknij ❄️ albo 🌧️, żeby zobaczyć podgląd. **Auto** wraca do prawdziwej pogody.
4. W **Ustawieniach** (⌘,) możesz włączyć uruchamianie po zalogowaniu.

## Rozwiązywanie problemów

- **Nic nie pada, choć za oknem pada** — dane pogodowe odświeżają się co 15 minut. Sprawdź też, czy nie jest włączony tryb niskiego zużycia energii albo wstrzymywanie na baterii.
- **Efekt nie pokazuje się w filmie na pełnym ekranie** — to celowe. Wyłącz „Ukrywaj nad aplikacjami na pełnym ekranie” w Ustawieniach.
- **Błąd `resource fork, Finder information…` przy budowaniu** — projekt leży w folderze iCloud. Użyj `./scripts/install.sh` albo sklonuj projekt np. do `~/Developer`.

## Jak to działa

- **Pogoda:** `api.open-meteo.com/v1/forecast` z `current=weather_code,precipitation,snowfall,wind_speed_10m,wind_direction_10m,…`. Kody pogody WMO zamieniamy na efekty, a ich intensywność koryguje zmierzony opad (przeliczony z interwału 15 minut na godzinę).
- **Efekty:** na każdym ekranie jest przezroczyste okno nad zwykłymi oknami (pod paskiem menu i Dockiem), które nie przechwytuje kliknięć, z warstwami `CAEmitterLayer`. Parametry (gęstość, prędkość, kąt, czas życia) liczy czysta funkcja `EmitterSpec.specs`, pokryta testami. Obrazki cząsteczek są generowane w kodzie.

Dane pogodowe: [Open-Meteo.com](https://open-meteo.com) (CC BY 4.0).

## Struktura

```
Flurry/
├── project.yml
├── Flurry/
│   ├── App/        FlurryApp (pasek menu), AppModel
│   ├── Weather/    model pogody, kody WMO → efekty, klient Open-Meteo
│   ├── Effects/    EmitterSpec, obrazki cząsteczek, widok z CAEmitterLayer, okna nakładki
│   ├── Services/   monitor zasilania
│   ├── Views/      okienko z paska menu, wyszukiwarka miasta, ustawienia, motyw
│   └── Resources/
├── FlurryTests/   testy + prawdziwe odpowiedzi Open-Meteo (Fixtures)
└── scripts/        install.sh, check.sh, generate_icon.swift
```

## Licencja

MIT — szczegóły w pliku [LICENSE](LICENSE).
