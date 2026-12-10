# Háttérértesítések

A háttérellenőrzés az Android JobScheduler szolgáltatásával működik, nem a képernyőhöz vagy egy nyitva tartott alkalmazáshoz kötődik. A megújítható KRÉTA-munkamenet és az értesítési előzmények titkosított helyi tárban maradnak.

1. Jelentkezz be, majd a Beállítások értesítési részében engedélyezd az értesítéseket. Android 13-tól a rendszer engedélykérését is jóvá kell hagyni.
2. Válaszd ki a kategóriákat. A **Naplózott óra** külön kikapcsolható, a többi értesítés megmarad.
3. Az **Ellenőrzés most** gomb egyszeri háttérmunkát kér az Androidtól. Az utolsó sikeres ellenőrzés ideje és egy esetleges általános hiba ugyanitt látszik.

A rendszer által ütemezett időszakos ellenőrzés kb. 15 percenként futhat, internetkapcsolat esetén. Az első adatválasz csendes alapállapotot készít: a régi bejegyzéseket nem küldi ki új értesítésként. Az eseményazonosítókat újraindítások között is megjegyezzük.

A munka az alkalmazás normál bezárása vagy az előzményekből történő elhúzása után is ütemezve marad, és újraindítás, illetve alkalmazásfrissítés után helyreáll. A Doze, az energiatakarékosság és az Android háttérkvótái késleltethetik a futást. A **Kényszerített leállítás** után az Android csak az alkalmazás következő megnyitásakor engedi újra a háttérmunkát. Ez időszakos ellenőrzés, nem szerveroldali, azonnali push szolgáltatás.

A diák- és szülői kiadás az új jegyeket, házi feladatokat, bejelentett dolgozatokat és a közelmúlt naplózott óráit ellenőrzi. A teljes tanéves órarendet nem tölti le a háttérben.
