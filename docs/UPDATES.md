# Alkalmazáson belüli frissítés

A Grafit a `VKornel1031/Grafit-` repository nyilvános GitHub Release-eit figyeli. Ha újabb stabil kiadást talál, a felugró ablakban a **Letöltés és telepítés** gomb:

1. letölti az APK-t az alkalmazás saját gyorsítótárába, folyamatjelzővel (megszakadt letöltésnél folytatja, hibánál újrapróbálja);
2. ellenőrzi a méretet és a GitHub által közölt SHA-256 értéket, valamint hogy a csomag `hu.grafit`, újabb buildszámú és a telepítettel azonos kulccsal aláírt;
3. ha kell, elkéri az „Ismeretlen alkalmazások telepítése” engedélyt, és visszatéréskor magától folytatja;
4. elindítja az Android telepítőjét; a felhasználó egy koppintással megerősíti.

## Kiadás közzététele, hogy a frissítő megtalálja

- A Release **ne legyen draft vagy pre-release**, a repository legyen nyilvános.
- Címke: `v<verzió>`, például `v3.5.1`. A verziónak meg kell egyeznie a `versionName` értékével, és a `versionCode`-ot is növelni kell.
- Melléklet: **egy aláírt `.apk`**, például `grafit-3.5.1.apk`. A fájlnévben ne legyen `debug`, `unsigned` vagy `androidTest`. Több APK esetén a nevében `release`-t tartalmazó élvez elsőbbséget.
- Az APK-t **ugyanazzal a kulccsal** kell aláírni, mint a telefonon lévő változatot, különben az Android nem tudja frissíteni.
- Ajánlott a `release-manifest.json` csatolása is (a `scripts/build-release.sh` elkészíti); ebből a frissítő azonos verziószám mellett is felismeri az újabb buildet.

Kézi közzététel a GitHub CLI-vel:

```bash
gh release create v3.5.1 grafit-3.5.1.apk --repo VKornel1031/Grafit- --title 'Grafit 3.5.1' --notes-file releases/3.5.1.md
```

Vagy a weben: **Releases → Draft a new release**, címke `v3.5.1`, húzd be az APK-t, majd **Publish release**.
