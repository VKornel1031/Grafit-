# Grafit Browser – KRÉTA-belépés és intézménylista

Teljes, külön projektként futtatható forráskód. A Grafit-Web marketingoldalt nem módosítja.

- A **Bejelentkezés a KRÉTA-val** gomb mindig látható. Regisztrált webes OAuth nélkül a Grafit intézményválasztós KRÉTA-belépését nyitja meg; regisztrált webes klienssel a szolgáltató saját belépőoldalát nyitja.
- Az intézménylista megnyitáskor rögtön betöltődik. Több hivatalos forrás, API-felderítés, eltérő JSON-formátumok, független hivatalos intézménykereső, időkorlát és újrapróbálás.
- Explicit Vercel API-útvonal. A teljes projektet használd, az `api` és `server` mappával együtt.

```sh
cd grafit-browser
npm ci
npm run dev -- --port 3000
```

41 Node teszt, 19 Chromium teszt és a kiadási build sikeres. A tesztek fiktív KRÉTA-válaszokat használnak; élő fiókkal a saját tárhelyen még ellenőrizni kell. Az éles beállításokat a ZIP-ben található README és `.env.example` írja le.
