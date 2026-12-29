# Mody do Buzz! Quiz World Recomp

[Pliki do pobrania](https://github.com/mario910/buzz-mods/releases/latest) · [Tworzenie modów](authoring.md) · [Paczki zasobów](resource-packs.md) · [Formaty Classic Rounds](../mods/classic-rounds/README.md)

## Character Roster Expansion i API 6

Zainstaluj zgodne wersje gry i Question Studio z API 6. W zakładce Mods zainstaluj CharacterRoster.buzzmod. Gra zablokuje włączenie moda, dopóki nie przygotujesz zasobów. Jeśli masz już odpowiedni plik .buzzresources, zainstaluj go w tym samym katalogu gry i włącz mod.

Aby przygotować własną paczkę dla swojej wersji Quiz World (1.00 lub 1.02), otwórz narzędzie moda w Studio. Wskaż Quiz TV, Ultimate Music Quiz lub obie gry. Może to być odszyfrowany obraz ISO albo plik PS3_GAME/PARAM.SFO z wypakowanej gry. Opcjonalnie wpisz nazwy postaci oddzielone przecinkiem, np. Ash,Nerd. Zapisz i zainstaluj wynik. Sprawdź listę zaimportowanych postaci, a następnie uruchom grę ponownie. Pierwsza instalacja zasobów włącza mod automatycznie. Po zmianie regionu lub wersji gry zaimportuj zapisaną paczkę .buzzresources. Studio dopasuje ją do nowej instalacji.

Tryb Extend zachowuje kolejność już dodanych postaci. Aby dodać postacie z drugiej gry, wystarczy wskazać jej płytę. Tryb Replace tworzy listę od nowa. Zgodność zależy od zawartości archiwów. Jeśli brakuje nagrań w języku gry, mod użyje dostępnego głosu z płyty. Jeśli postać zniknie, gra tymczasowo podstawi jedną ze standardowych postaci. Po ponownej instalacji przywróci wybór według identyfikatora. Zmiana imienia profilu lub wybór innej postaci w tym czasie zastępuje zapamiętany wybór.

Dla autorów przygotowaliśmy [SDK i przykłady](../sdk/README.md).

## Chcę zagrać

Otwórz zakładkę **Mods** w grze, BuzzSetup albo Question Studio. Sprawdź, czy wszystkie programy wskazują ten sam katalog gry. Wybierz mod z oficjalnego katalogu lub zainstaluj pojedynczy plik `.buzzmod` z wydań GitHuba. Nie rozpakowuj go. Mod może uruchamiać skrypty Lua, więc sprawdź jego źródło. Włącz mod i uruchom grę ponownie.

- **Classic Rounds** dostarcza dziewięć rund, ich oprawę i głos prowadzącego. Żeby w nie zagrać, wybierz paczkę pytań, która ma te rundy w planie gry. Własny projekt otwórz w Studio, wybierz typy rund i ponownie zbuduj paczkę. Sama instalacja biblioteki nie zmienia wcześniej wyeksportowanych pytań.
- **Remember Language** zapamiętuje wybór z ekranu flag. W ustawieniach możesz zmienić język albo przywrócić pytanie o język przy starcie.
- **Skip Buzzer Instructions** pozwala osobno pominąć instrukcję podłączania kontrolerów i ostrzeżenie o dwóch zestawach.

## Mody rozgrywki

Cztery dodatki działają w rekompie bez Classic Rounds. [Instrukcja instalacji](gameplay.md) opisuje zależności. Przy aktualizacji z poprzednich przykładów zachowasz dotychczasowe identyfikatory.

- **Extended Rounds** pozwala grać w Pass the Bomb, Pie Fight, Point Stealer i Eliminator w 5–8 osób. W Studio wybierz rundę z gwiazdką w planie dla ośmiu graczy i zbuduj paczkę. Do Pie Fight w osiem osób użyj wersji gry z poprawionym buforem SPU. Starsza wersja może się zawiesić.
- **Pie Fight Scoring** przyznaje punkty według [tabeli miejsc](../mods/pie-scoring).
- **Double Pie Fight Points** wymaga Pie Fight Scoring od wersji 1.1.0 i podwaja punkty zdobyte w tej rundzie.
- **No Answer = Wrong Answer** odbiera po jednym życiu uczestnikom Eliminatora, gdy nikt nie odpowie. Ostatnie życie jest chronione.

Extended Rounds, Pie Fight Scoring i No Answer powstały na podstawie [BuzzQWMods autorstwa eftsev](https://github.com/eftsev/BuzzQWMods). Mnożnik punktów przygotowali autorzy portu.

## Chcę stworzyć własny mod

Zainstaluj Pythona 3.10 lub nowszego. Uruchom PowerShell w głównym katalogu repozytorium. Narzędzia z przykładów korzystają wyłącznie z biblioteki standardowej.

```powershell
python modkit.py pack examples/hello local/Hello.buzzmod
New-Item -ItemType Directory -Force local/sandbox/dev_hdd0
BuzzQuestionStudio --mods install --runtime local/sandbox --file local/Hello.buzzmod
BuzzQuestionStudio --mods list --runtime local/sandbox
BuzzQuestionStudio --show-mods --mod-runtime local/sandbox
```

Jeśli Studio nie jest w PATH, zamiast `BuzzQuestionStudio` wpisz np. `& "D:\Buzz\BuzzQuestionStudio.exe"`, podając własną ścieżkę. Na liście powinien pojawić się `example.hello`. Pusty katalog wystarcza do testu instalacji. Żeby sprawdzić wykonanie skryptu, zainstaluj plik w prawdziwej grze, włącz przełącznik i uruchom ją z tej samej konsoli po ustawieniu `$env:BUZZ_TRACE_ROUNDS='1'`. W nowym dzienniku odszukaj `hello`. Powtórz próbę po wyłączeniu przełącznika i restarcie.

Skopiuj przykład i zmodyfikuj go u siebie.

```powershell
Copy-Item examples/hello local/moj-mod -Recurse
```

1. W [manifest.json](../examples/hello/manifest.json) zmień `id` na własny, np. `moje.quiz`, dodaj nazwę, opis i wersję. Pole `entry` wskazuje plik uruchamiany przez grę.
2. W `menu` zdefiniuj przełącznik. Ten sam identyfikator wpisz w `translations.pl` i w wywołaniu `Buzz.setting` w [scripts/init.lua](../examples/hello/scripts/init.lua). Tłumaczymy etykiety, identyfikatory pozostają stałe.
3. Uruchom `python modkit.py pack local/moj-mod local/MojMod.buzzmod`. Przy kolejnej próbie wybierz nową nazwę pliku wynikowego. Pakowarka nie nadpisuje istniejących modów.
4. Sprawdź działanie po instalacji, wyłączeniu i ponownym włączeniu. Przy kolejnej publikacji zwiększ `version`. Szczegóły opisuje [przewodnik po API](authoring.md).

## Chcę dodać grafikę i dźwięk

Uruchom `python examples/make_marker.py`. Powstanie `local/Marker.buzzmod` z prostym symbolem i krótkim dźwiękiem. To biblioteka dla skryptu rundy. Po instalacji nic nie pojawi się samoczynnie na ekranie.

W manifeście moda korzystającego z zasobów dodaj `"requires": ["example.marker"]`. W skrypcie rundy załaduj bibliotekę przez `IncludeScript("@buzz-port/rounds", "example.marker")`. Po sprawdzeniu dostępności funkcji wywołaj `ExampleMarker("sound")` raz na początku, `ExampleMarker("draw")` przy odświeżaniu i `ExampleMarker("hide")` przy wyjściu, także po pominięciu animacji.

- **Własny dźwięk**. Umieść WAV w formacie PCM 16-bit w katalogu `my-wavs`. Polecenie `python modkit.py effects my-wavs my-library/effects.bin` tworzy bank efektów. Uzgodnij nazwy plików z nazwami używanymi w Lua. Zobacz [format BGT1](resource-packs.md#effects-bank).
- **Własna grafika**. Zacznij od [scene.txt](../examples/marker/scene.txt) i [opisu rekordów](resource-packs.md#scene-records). Po zmianie numeru obiektu zaktualizuj też [marker.lua](../examples/marker/scripts/marker.lua).
- **Podmiana archiwum gry**. Użyj [lokalnej nakładki API 2](resource-packs.md#2-local-archive-overlays). Zasoby powiązane z konkretną paczką pytań przygotuj [w Studio](resource-packs.md#3-optional-resources-for-a-question-pack).

## Jak sprawdzić Classic Rounds

Polecenie `python modkit.py inspect-classic` wypisze kolejność ikon, położenie danych w atlasie, liczbę nagrań, długości efektów i statystyki sceny. [README w katalogu moda](../mods/classic-rounds/README.md) opisuje pliki, kolejność odczytu, formaty binarne i narzędzia do ich odtworzenia.

Aby zbudować wszystkie siedem oficjalnych modów, uruchom `python build.py`. Wyniki, katalog i sumy kontrolne znajdziesz w `dist/`. Samo budowanie nie publikuje wydania.

Kod źródłowy jest na [licencji MIT](../LICENSE). Bank głosu prowadzącego podlega osobnej licencji **CC BY-NC 4.0**. Przed udostępnieniem zasobów sprawdź [warunki i autorów](../mods/classic-rounds/NOTICE.txt). Pliki wyciągnięte z własnej gry zachowaj lokalnie.

## API 4 i podział skryptów

Wszystkie siedem modów z tej gałęzi wymaga gry i Studio z API 4. Instalator nadal obsługuje API 1–3. Przy migracji ustaw `"apiVersion": 4`, zachowaj `entry` i usuń `event`, `events` oraz `hooks` z manifestu. W pliku wejściowym możesz połączyć kilka plików.

```lua
Buzz.include("scripts/players.lua")
Buzz.include("scripts/pie.lua")
Buzz.on("round.support", function(ctx)
    Buzz.log(ctx.round)
end)
```

W pliku `scripts/pie.lua` zarejestruj np. `Buzz.hook.modifyArgs("Model.SetPosition", przesun)` po zdefiniowaniu funkcji `przesun`. Używaj dosłownych nazw i bezwarunkowych wywołań. Studio wstawia kod w miejscu `Buzz.include`, więc pliki widzą wcześniej zdefiniowane zmienne lokalne. Ścieżki liczą się od katalogu głównego moda. Każdy plik dołącz tylko raz. Po zmianach zainstaluj mod ponownie i uruchom grę od nowa.

Studio odczytuje rejestracje bez wykonywania kodu. Dwa mody API 4 obsługujące ten sam wyłączny event rozgrywki blokują się wzajemnie. W konflikcie ze starszą wersją API pierwszeństwo ma starszy dostawca. Kilka modów może reagować na to samo zdarzenie menu. [Pełny przykład i reguły konfliktów](api4.md).
