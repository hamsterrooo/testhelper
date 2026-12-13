# Spike: iPhone + osadzony zegarek, budowa w GitHub Actions

Spike WatchConnectivity (M0). Kod w `Shared/` jest wspólny dla obu aplikacji, `project.yml` (XcodeGen) składa z niego projekt Xcode, a workflow buduje niepodpisany IPA z zegarkiem w `Watch/`.

Nie kompilowałem tego (brak Xcode w moim środowisku). Jeśli workflow się wywróci, wklej mi `build.log` albo log kroku w całości.

## 1. Repo i build

Wymagane: `git` i `gh` (GitHub CLI, `gh auth login`). Przykład dla WSL lub PowerShell:

    cd spike-watch
    git init -b main
    git add .
    git commit -m "M0: spike WatchConnectivity"
    gh repo create spike-watch --private --source=.
    gh variable set BUNDLE_PREFIX --body "com.twojnick"
    git push -u origin main
    gh run watch
    gh run download $(gh run list --workflow build-spike --limit 1 --json databaseId -q ".[0].databaseId") -n spike

Zmienna `BUNDLE_PREFIX` musi być ustawiona przed pierwszym pushem (inaczej pierwszy run kończy się komunikatem o prefiksie i trzeba go uruchomić ponownie: `gh workflow run build-spike`). Prefix: małe litery, cyfry, kropki, myślniki, unikalny (np. `com.twojnick`).

Bez `gh`: utwórz repo na github.com, `git remote add origin <url>`, `git push -u origin main`, zmienną dodaj w Settings, Secrets and variables, Actions, Variables, a artefakt `spike` pobierz z zakładki Actions.

Koszt: runner macOS w prywatnym repo zużywa minuty z mnożnikiem (jeden build to kilka minut), w publicznym jest darmowy. W repo nie ma żadnych kluczy ani tokenów.

Artefakt `spike`: `Spike-unsigned.ipa`, `plists.txt`, `build.log` (trzymany 7 dni). W `plists.txt` sprawdź (i wklej mi go niezależnie od przebiegu testu):
- iPhone: bundle ID to `<prefix>.spike`,
- zegarek: bundle ID to `<prefix>.spike.watchkitapp`, `WKApplication` = true, `WKCompanionAppBundleIdentifier` = `<prefix>.spike`.

Workflow sam przerywa się z komunikatem, jeśli zegarek nie został osadzony w `Watch/`.

## 2. Podpis i instalacja (Windows, darmowe Apple ID)

To jest najmniej pewny krok. Kandydaci, w tej kolejności:

- Sideloadly: wyłącz "Use automatic bundle ID" i ustaw bundle ID iPhone'a na `<prefix>.spike`. Jeśli w logu pojawi się `Watch apps will be stripped from the IPA`, ten kanał odpada.
- WatchBridge (społecznościowy `iloader-for-windows`): instaluje IPA z hostem iPhone'a i zegarkiem, najpierw iPhone'a, potem zegarek.

Zegarek musi mieć włączony Developer Mode (Ustawienia, Prywatność i bezpieczeństwo). Po instalacji sprawdź, czy aplikacja Spike jest na zegarku. Jeśli nie, otwórz aplikację Watch na iPhonie, My Watch, i zainstaluj ją stamtąd.

Zapisz mi, który kanał i co dokładnie zadziałało albo padło.

## 3. Test (obie aplikacje uruchomione, iPhone i zegarek obok siebie)

1. **Widzi aplikację.** Status u góry: na iPhonie `paired=true watchApp=true`, na zegarku `companion=true`.
2. **Dociera w 2 s.** Zegarek otwarty na pierwszym planie, na iPhonie "Ping msg". Zalicza: `ACK msg ... RTT=` poniżej 2000 ms. Zrób 5 prób.
3. **Zamknięta aplikacja zegarka.** Wróć na tarczę, na iPhonie "Ping userInfo", potem otwórz aplikację zegarka. Zalicza: w logu `RECV userInfo ... od iphone`.
4. **Zegarek do zablokowanego iPhone'a.** Zablokuj iPhone'a, na zegarku "Ping msg". Zalicza: na zegarku `ACK msg`, a po odblokowaniu w logu iPhone'a `RECV msg ... od watch`.

Log jest zapisywany, więc zostaje po zamknięciu aplikacji.
