# Grafit Browser · KRÉTA-belépés asztali böngészőben

## Belépés a KRÉTA saját oldalán

Az asztali Chrome-hoz és Edge-hez készült bővítmény a böngésződben futtatja a Grafit felületét. Nincs szükség külön kiszolgálóra vagy OAuth-kliensazonosítóra.

1. Csomagold ki a `grafit-extension.zip` fájlt egy állandó mappába. Forrásból a `npm ci`, majd a `npm run build` parancs készíti el a bővítményt a `dist-extension` mappában, a ZIP-et pedig a `dist` könyvtárban.
2. Nyisd meg a `chrome://extensions` vagy az `edge://extensions` oldalt. Kapcsold be a fejlesztői módot, és válaszd a **Kicsomagolt bővítmény betöltése** lehetőséget. Azt a mappát jelöld ki, amelyben a `manifest.json` található.
3. Kattints a Grafit ikonjára a bővítmények között. A KRÉTA intézménykeresőjében válaszd ki az iskoládat, jelentkezz be a KRÉTA saját oldalán, és nyisd meg a tanulói naplót. A kétlépcsős azonosítást is a KRÉTA kezeli.
4. A Grafit külön lapon nyílik meg. Ha ez elmarad, kattints a Grafit ikonjára a KRÉTA faliújságán vagy az Osztályzatok oldalon. Ha telepítés előtt nyitottad meg a naplót, először töltsd újra az oldalt.

**Hagyd nyitva a napló lapját.** A bővítmény ezen keresztül olvassa a napló adatait. Ha bezárod a lapot, másik oldalra lépsz vagy lejár a belépés, újra meg kell nyitnod a Grafitot a naplóból. A profilban a **Grafit leválasztása** törli a Grafit helyi adatait. A KRÉTA-fiókodból a naplóban tudsz kijelentkezni.

A bővítmény a tanulói jegyeket, órarendet, hiányzásokat, órákhoz rendelt házi feladatokat, bejelentett számonkéréseket és faliújságot jeleníti meg. Az Üzenetek az e-Ügyintézés oldalán nyílik meg. A napló felépítése intézményenként és verziónként eltérhet. A bővítmény nem fut a KRÉTA azonosítási oldalán, nem olvas jelszót vagy sütit, és nem küld tanulói adatot a Grafit szerverének. A lekérdezések a megnyitott iskola saját domainjén belül maradnak. A Grafit a már letöltött adatokat és beállításokat a bővítmény helyi tárában tárolja.

## Forrás és ellenőrzés

A teljes projektet és az indítási útmutatót a `grafit-browser-0.1.0-kreta-portal-source.zip` tartalmazza. A kész bővítményhez csak a `grafit-extension.zip` kell.

A 41 Node-teszt és a 20 böngészőteszt sikeresen lefutott. A KRÉTA-válaszokat és a bővítmény üzenetküldését szimuláltuk. A telepítést és a valódi iskolai belépést még ellenőrizni kell.
