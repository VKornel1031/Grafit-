# Grafit Browser 1.2.0 · Stable version

[Chrome és Edge bővítmény](grafit-extension.zip) · [Teljes forráskód](grafit-browser-source.zip) · [SHA-256](SHA256SUMS.txt)

## Belépés a KRÉTA saját oldalán

Az asztali Chrome-hoz és Edge-hez készült bővítmény a böngésződben futtatja a Grafit felületét. Nincs szükség külön kiszolgálóra vagy OAuth-kliensazonosítóra.

1. Csomagold ki a `grafit-extension.zip` fájlt egy állandó mappába. Forrásból a `npm ci`, majd a `npm run build` parancs készíti el a bővítményt a `dist-extension` mappában, a ZIP-et pedig a `dist` könyvtárban.
2. Nyisd meg a `chrome://extensions` vagy az `edge://extensions` oldalt. Kapcsold be a fejlesztői módot, és válaszd a **Kicsomagolt bővítmény betöltése** lehetőséget. Azt a mappát jelöld ki, amelyben a `manifest.json` található.
3. Kattints a Grafit ikonjára a bővítmények között. A KRÉTA intézménykeresőjében válaszd ki az iskoládat, jelentkezz be a KRÉTA saját oldalán, és nyisd meg a tanulói naplót. A kétlépcsős azonosítást is a KRÉTA kezeli.
4. A Grafit külön lapon nyílik meg. Ha ez elmarad, kattints a Grafit ikonjára a KRÉTA faliújságán vagy az Osztályzatok oldalon. Ha telepítés előtt nyitottad meg a naplót, először töltsd újra az oldalt.

**Hagyd nyitva a napló lapját.** A bővítmény ezen keresztül olvassa a napló adatait. Ha bezárod a lapot, másik oldalra lépsz vagy lejár a belépés, újra meg kell nyitnod a Grafitot a naplóból. A profilban a **Grafit leválasztása** törli a Grafit helyi adatait. A KRÉTA-fiókodból a naplóban tudsz kijelentkezni.

A bővítmény a tanulói jegyeket, órarendet, hiányzásokat, órákhoz rendelt házi feladatokat, bejelentett számonkéréseket és faliújságot jeleníti meg. Az Üzenetek az e-Ügyintézés oldalán nyílik meg. A napló felépítése intézményenként és verziónként eltérhet. A bővítmény nem fut a KRÉTA azonosítási oldalán, nem olvas jelszót vagy sütit, és nem küld tanulói adatot a Grafit szerverének. A lekérdezések a megnyitott iskola saját domainjén belül maradnak. A Grafit a már letöltött adatokat és beállításokat a bővítmény helyi tárában tárolja.

## Grafit Browser 1.2.0 · stabil kiadás

A korábbi bővítmény frissítéséhez csomagold ki az új ZIP-et ugyanabba a mappába. A bővítmények oldalán kattints a Grafit újratöltésére, majd frissítsd a KRÉTA lapját. A régi Grafit-lapot zárd be, és nyisd meg újra a bővítményt. A mappa megtartásával a helyi beállításaid is megmaradhatnak.

- **Jegyek** – A Grafit az iskola által megadott osztályzattáblákat ellenőrzi. Ha a lekérdezés sikertelen, nyisd meg az **Osztályzatok** oldalt a KRÉTA naplóban. Várd meg a táblázat betöltését, majd kattints a Grafit ikonjára ezen a lapon. A bővítmény a megjelenített jegyeket csak az aktuális tanuló azonosítójának ellenőrzése után olvassa be.
- **Profil** – Ha a napló fejlécéből hiányzik a név, a bővítmény a saját adatlapodon keresi a családi nevet és az utónevet. A többi adatmezőt nem menti el. A helyi név továbbra is elsőbbséget élvez.
- **Órarend** – A hosszú tantárgynevek több sorban jelennek meg. A teljes név az óra részleteiben és az egérmutató alatt is látható.
- **Felület mérete** – A Beállítások → Megjelenés alatt 75% és 125% között méretezheted a teljes felületet. A 100% az eredeti méret. A Betűméret külön állítható. A két beállítást a böngésző fiókonként menti.
- **Teljes képernyő** – A felület széles kijelzőn kitölti a böngészőablakot. Asztali böngészőben a frissítés melletti ikonnal teljes képernyőre válthatsz. Kilépéshez nyomd meg az Esc billentyűt vagy kattints ismét az ikonra.
- **Karácsonyi mód** – A Beállítások → Megjelenés oldalon kapcsolhatod be. Az ünnepi színek világos és sötét témával is működnek. A kezdőlap az utolsó 60 napban december 24-ig számol vissza. A hóesést külön kikapcsolhatod. A rendszer csökkentett mozgás beállítása és a Kevesebb animáció kapcsoló egyaránt leállítja a hóesést.
- **Névjegy** – A verzió, a weboldal, a GitHub-projekt és a licencek a profilból és a Beállításokból érhetők el. A böngészős változatban megszűnt a GitHub-frissítéskeresés.

## Ellenőrzés

A 42 Node-teszt és a 27 böngészőteszt sikeresen lefutott. A KRÉTA-válaszokat és a bővítmény üzenetküldését szimuláltuk. A telepítést és a valódi iskolai belépést még ellenőrizni kell.
