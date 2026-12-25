ONE PULL PORTAL v1.0.4-rc5-security
==========================
WoW Forever Interface 16001 / 16002. Lokale Beta.

UPDATE VON 0.1.0 / 0.2.x
1. Im Spiel ausloggen (damit SavedVariables gespeichert werden), WoW schließen.
2. ZIP entpacken und den enthaltenen Ordner OnePullPortal in
   C:\World of Warcraft\_forever_\Interface\AddOns
   kopieren, vorhandene Addon-Dateien ersetzen.
3. NICHT die WTF/SavedVariables löschen. Die lokale Datenbank wird beim
   nächsten Login auf Schema 2 migriert. Namen mit altem abschließendem
   Bindestrich werden bereinigt; Kunden-/Sperrhistorie bleibt erhalten.
4. WoW starten, /opp, dann Start.

NEU IN 1.0.4 RC5 Security
- Community-Sync verbindet sich auf Wunsch automatisch, ohne Einladung.
- Keine Änderung am Spielablauf.

NEU IN 1.0 RC1
- Neuer eigenständiger Windows-Installer mit enthaltenem signiertem Addon
  und Sync-Client, auch ohne Internet oder Zugangscode.
- Keine Änderung am bisherigen Spielablauf; bestehende Einstellungen und
  SavedVariables bleiben erhalten. Release Candidate, noch kein finaler Stand.

NEU IN 0.8.0
- Intelligente Gruppenplanung: gemeinsame Ziele bevorzugt, ältere Anfragen
  haben Vorrang. Freie Plätze werden auch für andere Ziele genutzt.
- Optionaler Stammkundenrabatt und lokale Kundenbewertung; feste Preise pro
  Auftrag. Keine automatische Sperre aufgrund einer Bewertung.
- Historie: Mindestpreis/Trinkgeld/Kostenlos, Einnahmen pro Ziel und aktiver
  Dienststunde, geschätzte Runenkosten. Neue Auswertung ab dieser Version.
- Vorratswarnungen für Wasser, Brot und Runen; Grenzen einstellbar.
- Drei individuell anpassbare Werbeprofile; Rechtsklick auf Werben wechselt
  das Profil. Gemeinsamer Mindestabstand, Versand nur auf Klick.
- Portalzauber und geschützte Aktionen weiterhin per eigener Eingabe.

NEU IN 0.7.1
- Eigener goldener Button „Werben“ im Haupt- und Mini-Fenster.
- Ein Klick sendet den individuell eingestellten Werbetext in den
  konfigurierten Kanal. Kein automatischer Chatversand.
- Countdown zeigt den gemeinsamen Mindestabstand für Button, /opp ad und
  Aktionstaste. Der Mindestabstand bleibt auch nach /reload erhalten.
- Nur bei aktivem Dienst, außerhalb von Übungsmodus, Kampf und AFK-Pause.

NEU IN 0.7.0
- Klick auf den Kundennamen öffnet den Auftrag: Portalziel, Wasser, Brot und
  Einzelpreis korrigieren; erneute Einladung unter den bestehenden Limits.
- Preis wird pro Auftrag festgehalten. Globale Preisänderungen wirken auf
  neue Aufträge; echte Bestelländerungen vor Einladung werden neu berechnet.
  Nach Zahlung oder Lieferung bleibt der Einzelpreis gesperrt.
- Überspringen und Sperren bereits bezahlter / belieferter Aufträge erfordern
  Bestätigung. Während Handel oder zugehörigem Zauber nicht entfernbar.
- Beim Login gespeicherte Aufträge automatisch wiederherstellen (abschaltbar);
  der Dienst bleibt pausiert. Alte offene Zahlungen / Lieferungen bleiben
  erhalten, unbezahlte Aufträge nur fünf Minuten nach letztem Speichern.
  Portal-Sperrzeit, abgeschlossene Kunden und offene verworfene Einladungen
  werden über /reload hinweg abgesichert.
- F8 / Aktionstaste kann ein über die normale Zauberleiste gewirktes Portal
  bestätigen. Gemeinsame Zauber zählen auch nach /reload nur einmal.
  Bei solchen Zaubern blockiert der Portal-Countdown weitere Einladungen.
- Rückfragen nach Zielstadt behalten Wasser/Brot und Abholort; zusätzliche
  Filter gegen Verwechslungen mit Materialien und Buffs.
- Gold pro Stunde verwendet aktive Dienstzeit statt Pausen / AFK / Kampf.
- Unbekannte Handelspartner werden nicht allein anhand einer früheren
  Handelsanfrage zugeordnet. Echter Erfolg und sicherer Empfänger nötig.

NEU IN 0.6.1
- Eindeutige Einladungsfehler "bereits in einer Gruppe" entfernen neue,
  unbezahlte und noch nicht belieferte Kunden sofort. Keine Blacklist.
  Weitere Anfragen desselben Spielers werden für 60 Sekunden ignoriert.
- Neue Anfragen von eigenen Gruppenmitgliedern werden ignoriert. Laufende
  Aufträge (insbesondere bestätigte Zahlungen und Waren) bleiben erhalten.
- Namenslose Gruppenfehler werden nur bei einer eindeutig zuordenbaren,
  gerade gesendeten Einladung berücksichtigt; keine falschen Löschungen.

NEU IN 0.6.0
- Bezahlte Kunden zuerst in der Anzeige; laufender Handel bleibt oben.
  Teilzahlungen folgen. Einladungsreihenfolge und Zahlungsschutz unverändert.
  Kostenlose Aufträge werden nicht fälschlich als bezahlt markiert.
- Wiederkehrer (+, ein früherer Abschluss) und Stammkunden (*, mindestens zwei
  Abschlüsse) violett markiert. Details im Tooltip; lokal, nicht im Upload.
  Anzeigeoptionen können beide Funktionen deaktivieren.
- Präzisere Erkennung von Kaufanfragen ("anyone selling portal"), Angeboten,
  erledigten Anfragen und Mengen ("2 stacks of water", "3x20 water").
  1 Stapel = 20 Stück; Preis-/Levelangaben sind keine Bestellmengen.
  "if possible" gilt nicht als Zielstadt Eisenschmiede. Zusatzfilter abschaltbar.
- Diagnose mit häufigsten Scanner-Ergebnissen. Sicherheitsprüfung gegen
  versehentliche Fertig-/Blacklist-Klicks, falls die Kundenliste umsortiert.
- Update über das Windows-Programm bei geschlossenem WoW.

NEU IN 0.5.0
- Kundenhistorie mit Suche, Aufträgen, Gesamtzahlung und Trinkgeld ab 0.5.
- Persönliche Einnahmen je Stadt, Stunde und Wochentag; Portalanzahl je Stadt.
  Detailauswertung beginnt ab 0.5. Vorhandene Gesamtwerte bleiben erhalten.
- Anonyme Portal-Detailstatistik (UTC-Tage, Zielstädte) für freiwilligen
  Community-Export. Keine Goldbeträge, Kundennamen oder Chatlogs im Statistikupload.
- Neue Windows-App mit Community-Dashboard, Moderation, Prüfbitten,
  Spracheinstellungen, Tray und signierten Updates.

NEU IN 0.4.2
- Sync-Anzeige in der Kopfzeile: letzter beim UI-Laden gelesener
  Windows-Verbindungsstatus. Nach 30 Sekunden wird er als alter Stand gezeigt.
- Auto-Sync im Windows-Programm alle 10 Sekunden. Ein echtes Live-Signal
  oder laufender Transfer aus WoW ist über die Addon-API nicht möglich.
- /reload oder Login lädt den Status und die Community-Liste, /reload bzw.
  Logout speichert den Export. Beim Update einmal WoW neu starten.

NEU IN 0.4.0
- Optionale geprüfte Community-Blacklist, getrennt von deiner persönlichen Liste.
- Windows-App lädt einen lokalen Snapshot; beim nächsten Login bzw. /reload
  wird die Liste übernommen. Ohne aktuelle Liste läuft der lokale Dienst weiter.
- Statistik-Export (Portale, Wasser, Brot) und lokale Meldekandidaten werden
  bei /reload oder Logout gespeichert. Die App sendet ausschließlich nach
  deinem ausdrücklichen Einverständnis. Keine Chatlogs oder Zahlungen.

NEU IN 0.3.1
- Pro Kunde: Fertig (grün), Überspringen und Blacklist.
- Fertig bucht ein manuell bestätigtes Portal und entfernt den Auftrag.
  Ein bereits gezähltes Portal wird nicht nochmals gezählt. Reine
  Wasser-/Brotaufträge zählen nicht als Portal; nur bestätigter Handel
  wird als Einnahme/Warenmenge erfasst.
- Manuelle Abschlüsse sind in der Historie gekennzeichnet.

NEU IN 0.3.0
- Neues Dashboard: dunkles Slate-Design, Statistik-Karten und klare Statusfarben.
- Einstellungen mit Seitenleiste und 12 thematisch getrennten Bereichen.
- Nachrichtenvorlagen nach gewählter Sprache statt einer endlosen Liste.
- Status, Blacklist, Historie und Diagnose bleiben erhalten. Scanner,
  Einladungen und Handels-/Portalabläufe unverändert.

NEU IN 0.2.2
- Handels-/Allgemeinkanäle werden auch anhand lokalisierter Kanalnamen
  erkannt (z.B. Handel - Deutsch 32), nicht nur anhand der Zone-ID.
- /opp status zeigt Chat-Eingang, Filter, Treffer, neue Kunden, Kanal-ID
  und ggf. Lua-Fehler an. /opp test portal UC prüft die reine Erkennung.
- Ein Fehler beim Zeichnen des Menüs stoppt den Scanner nicht mehr.

NEU IN 0.2.1
- Gemeinsame scrollbare Liste "Aktuelle Kunden" (bis zu 30 Aufträge):
  vollständiger Name, Bestellung, Gold, Zahlungs- und Einladungsstatus.
  Pro Zeile Minus zum Überspringen, X zum Sperren.
- Einladung aller geeigneten Kunden unabhängig von ihrer Zielstadt.
  Standard 0,6 Sekunden Abstand, maximal 4 Gastplätze einschließlich
  noch offener Einladungen. Kein Warten auf die erste Antwort, solange
  Plätze frei sind. Bei Ablehnung/Fehler rückt sofort ein Kunde nach
  (unter Beachtung des kurzen Abstands).
- Abgelehnt / bereits in Gruppe / nicht auffindbar / keine Antwort /
  API blockiert werden als Status angezeigt; Ursache bei Hover.
  Nicht eindeutig zuordenbare Fehlermeldungen werden nicht geraten.
- Zahlungsschutz vor Portal: standardmäßig auf offene Einladungen warten,
  damit später beitretende Unbezahlte kein offenes Portal benutzen.
  Optional unter Service deaktivierbar (Risiko unbezahlter Mitreise).
- Unterschiedliche Zielstädte in einer Gruppe werden getrennt bedient;
  Portal erst, wenn alle bekannten Gruppenmitglieder bezahlt haben.
  Ein Portal zählt nur die zu dieser Zielstadt gehörenden Kunden.
  Keine automatische Raid-Umwandlung oder künstliche Tastendrücke.

NEU SEIT 0.2.0
- Forever-Spielernamen korrekt: Vorname Nachname statt Name-Realm.
  Beispiel: Tiberius Stonehoof; kein Bindestrich am Ende. Einheitennamen
  werden über GetUnitName bzw. Vorname und Nachname aufgelöst.
- Aktionsbutton liegt über den Inhaltsflächen.
- Einladungsfehler werden aus passenden Systemmeldungen angezeigt.
- Bis zu vier Kunden mit gleicher Zielstadt; jede Zahlung separat.
  Ein Portal wird nur angeboten, wenn die Gruppe passend und bezahlt ist.
  Ein erfolgreicher Cast wird global einmal gezählt, nicht je Kunde.
- Standort-/Reichweitensignale, soweit die WoW-API sie liefern kann.
  Bei Trade-Chat ohne bestätigten Standort bleibt der Standort unbekannt.
  Unbekannte Standorte können in den Einstellungen ausgeschlossen werden.
- Start- und Zielstadt unterscheiden: z.B. "port to UC from TB".
- Direkte Flüsteranfrage "need portal" mit anschließender Stadtabkürzung
  erkennen; Frage- und Antworttexte sind einstellbar. Keine automatische
  Einladung ohne eindeutiges Ziel.
- Einlegen von Wasser/Brot über Aktionstaste (ein passender Stapel pro
  echtem Tastendruck, je nach API und Kundenlevel; andernfalls manuell).
- Erfolgsgebundene Zahlungsbuchung über GetTargetTradeMoney; zusätzlich
  kurze Nachlaufzeit für Trinkgeld nach Portal.
- Portal-Countdown (Standard 60 s, geschätzt), Gruppenbereinigung mit
  eigenem Tastendruck, Kunden-/Einladungstimeouts, lokale Freundesliste.
- Optionaler Vorrat, manuell ausgelöste Werbung mit Cooldown,
  Minimap-Button, Übungsmodus, Warteschlange manuell wiederherstellbar.
- Reagenz-Anzeige (Zaubernutzbarkeit, manuell "frei" bei Reagenzwirtschaft);
  kein geratenes Talent oder automatische Beschaffung.

BEDIENUNG
/opp          Fenster
/opp on       Start
/opp off      Pause
/opp settings Einstellungen
/opp mini     Mini-Modus
/opp debug    Diagnose
/opp practice Übungsmodus an/aus (keine echten Aktionen)
/opp resume   gespeicherte Aufträge laden (unbezahlte max. 5 Minuten)
/opp ad       Werbung einmal manuell senden
/opp test portal to UC from TB  Scanner testen (ohne Einladung)

Aktionstaste: Einstellungen > Anzeige > Aktionstaste aktivieren.
F8 ist voreingestellt. Nur bei geöffnetem und aktivem Dienst temporär
belegt. Alternativ den violetten Button anklicken.
Im Handel zeigt der Button Einlegen oder Bestätigen. Zahlung nur nach
Erfolgsmeldung mit sicher erfasstem Angebot; nie nur aufgrund der Anzeige
im Handelsfenster. Kunden, bei denen keine sichere Zuordnung möglich war,
werden nicht als bezahlt markiert. Normale WoW-Taste als Rückfall.
Die Einladung wird erst durch tatsächlichen Gruppenbeitritt bestätigt.
Optional können Nachrichten sofort beim Einladungsversuch verschickt werden.
Einladungs-/Nachrichtenlimits schützen vor Wiederholungen.
Bei einer aktiven Portalöffnung wird die nächste automatische Einladung
vorsichtshalber erst nach dem Countdown und notwendigen Gruppenbereinigung
erlaubt (keine unbezahlten Kunden in ein noch offenes Portal).
Bediente Kunden nur per eigenem Tastendruck entfernen, sofern zuvor durch
das Addon eingeladen und als fertig erfasst. Kein Auto-Kick. Bei unbekannter
oder fremder Gruppenzusammensetzung selbst prüfen/Gruppe auflösen.
Die App kann nicht sicher wissen, ob ein Spieler tatsächlich durch das
Portal gegangen ist; der Abschluss bezeichnet den erfolgreichen Cast.
Die Wiederherstellung ist standardmäßig automatisch, alternativ /opp resume; Dienst bleibt aus,
damit bei neuem Login keine ungewollten Aktionen passieren.
Bei Wasser/Brot müssen mögliche niedrigere oder neue Ränge im Client
validiert werden; unterstützt die vorhandenen Classic-Rang-IDs.

STANDARD
- Deutsch/Englisch; insgesamt 8 konfigurierbare Erkennungssprachen und
  Nachrichtenvorlagen. Menü ist Deutsch.
- 50 Silber Mindestpreis pro Portal, 0 Silber pro angefangene 20 Wasser/Brot.
  Individuell änderbar, Trinkgeldmodus oder persönliche Freunde kostenlos.
- Chat 2 + eingehende Flüsternachrichten. Weitere Kanäle per Einstellung.
- Default max. 4 Kunden gleichzeitig (auch unterschiedliche Zielstädte). Bei Bedarf Gruppengröße 1.
- Einladungsversuch automatisch, Handelsanfrage öffnen je nach API;
  Zaubern, Handelsabschluss und Werbung nie unbeaufsichtigt.
- Keine externen Tastenmakros, keine Umgehung von geschützten WoW-Funktionen.

TESTSTATUS
436 automatisierte Lua-Prüfungen; simulierte UI mit 12 Einstellungsseiten,
Kundeneditor und Bestätigungsdialogen. Echte Forever-API, Abmessungen sowie
Ereignisreihenfolgen für Handel, Zauber und Gruppenwechsel müssen im laufenden
Spiel überprüft werden. /opp status oder /opp debug zur Fehlersuche.
Community-Import und Statistik-Export sind seit 0.4 optional verfügbar;
siehe README der Windows-App. Kein echter Datei-Livezugriff im Addon.
