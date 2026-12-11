# Android Developer 4.0.0: Tanuló mód és Üzenetek

Belépési pont: profil → Eszközök / Egyéb → Tanuló mód vagy Üzenetek. A verzió 4.0.0, a versionCode 35, a csomag hu.grafit és a Developer version jelvény változatlan.

## Tanuló mód

Az Eredeti jegyek nézet közvetlenül a szinkronizált adatokat használja. Az Ötös tanuló mód minden számszerű osztályzatot helyben ötösként mutat. Az Egyéni tanuló mód közös 1–5 alapértéket és jegyenkénti felülírást enged; alapérték nélkül az eredeti jegyek maradnak. A szöveges értékelések nem alakulnak számszerű jeggyé. Az appon belüli átlagok és grafikonok követik a helyi nézetet. A gyári nézet egy érintéssel visszaállítható.

A beállítások fiókonként titkosítva mentődnek. A szerveren és a szinkronizált gyorsítótárban semmilyen jegy nem módosul. Az értesítések és widgetek továbbra is az eredeti jegyeket használják. A helyi nézetet a felület jelzi.

## KRÉTA Üzenetek

Natív Beérkezett és Elküldött mappa, helyi keresés, teljes üzenet, olvasási visszajelzés, tanári címzettlista, új üzenet, válasz és titkosított helyi piszkozat. Küldés előtt a címzettet és tárgyat megerősítő párbeszéd látszik. A fiók napi küldési keretét és egycímzettes korlátját az app a KRÉTA-tól kéri le, küldéskor újraellenőrzi. Az Üzenet értesítési kategória a meglévő Android háttérellenőrzésben külön kapcsolható és szövegezhető. A régi üzenetek első betöltése nem küld értesítéssorozatot.

A teljes API-bázis `https://eugyintezes.e-kreta.hu/api/v1/`; a jogosultság a meglévő OAuth-munkamenet `kreta-eugyintezes-webapi.public` scope-jából származik. GET: `kommunikacio/postaladaelemek/sajat`, `kommunikacio/postaladaelemek/{id}`, `kommunikacio/cimezhetotipusok`, `kreta/alkalmazottak/tanar`, `kommunikacio/uzenetek/kuldhetok/korlat`. POST: `kommunikacio/postaladaelemek/olvasott` és `kommunikacio/uzenetek`. Az adatmezők forrása a kreta.js API-referencia; a teljes MIT licenc az offline katalógusban található.

A HTTP 200 válaszban jelzett KRÉTA üzleti hiba nem minősül sikeres küldésnek. A címzettválasztó a fiókhoz engedélyezett tanári címzettípust használja. A küldés nem ismétlődik meg automatikusan hálózati hiba vagy 5xx után. Bizonytalan válasznál a piszkozat és a folyamatban lévő küldés jelzése az alkalmazás újraindítása után is megmarad, és az app az Elküldött mappa ellenőrzését kéri. A 401-es, elutasított kérés egyszer a frissített tokennel ismételhető. Nincs automatikus átirányítás, és a token nem kerül böngészős URL-be. A mellékletek neve látható; letöltésükhöz a KRÉTA webes felületét megnyitó gomb használható. Mellékletfeltöltést ez a változat nem ad hozzá.

A háttérellenőrzést Android ütemezi, nagyjából 15 perces időközzel, energiatakarékosságtól függően. Kényszerített leállítás után az appot újra kell nyitni. Ez nem szerveroldali push szolgáltatás. Valódi tanári vagy tanulói üzenetet a fejlesztői ellenőrzés nem küld; a protokoll ellenőrzése MockWebServerrel történik.
