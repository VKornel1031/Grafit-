# Grafit Browser – bejelentkezési javítás

Önálló böngészős kliens, teljes forráskód. A Grafit-Web marketingoldalt nem módosítja.

A belépés intézménykereséssel indul, ékezet nélküli iskolanévvel vagy településsel is használható. Nincs mobil callback és kézzel bemásolandó visszatérési URL. A szolgáltató saját OAuth oldala csak regisztrált, azonos originű webes klienssel jelenik meg.

Kicsomagolás után:

```sh
cd grafit-browser
npm ci
npm run dev -- --port 3000
```

34 Node teszt, 16 Chromium teszt és a kiadási build sikeres. Élő KRÉTA-fiókot nem használtunk a tesztekben. Éles környezetben saját `GRAFIT_SESSION_SECRET` szükséges. A részletes beállításokat a ZIP-ben található README tartalmazza.
