## Teleweb
Teleweb ist eine schlichte Internetseite, die den einfachen (Mobilgeräte-optimierten) Zugriff auf das Live-Programm der Öffentlich-Rechtlichen und eine Handvoll frei empfangbarer Privat- und Auslandssender ermöglicht. Die Bild-in-Bild-Funktion steht in Chrome, Edge und Safari (iPad/Mac) zur Verfügung. Der zuletzt gesehene Sender wird gemerkt, sobald er wirklich läuft, und beim nächsten Besuch automatisch wieder gestartet.

### Demo
- Eine aktuelle Live-Version lässt sich auf [https://christian-grafe.de/tv](https://christian-grafe.de/tv) begutachten.

![Teleweb mit laufendem Sender und geöffneter Senderliste](pics/screen-teleweb.png)

### Bedienung
- **Sender** öffnet die Senderliste, die Pfeilknöpfe schalten einen Sender weiter bzw. zurück.
- Der Player startet stummgeschaltet (Autoplay-Regel der Browser); der Lautsprecher-Knopf schaltet den Ton ein.
- Medientasten (Tastatur, Kopfhörer, Sperrbildschirm) für „nächster/vorheriger Titel“ zappen ebenfalls durch die Sender.
- Fällt ein Sender aus, meldet die Seite das und versucht es viermal mit wachsendem Abstand erneut (3, 10, 30 und 60 Sekunden). Danach bleibt der Knopf **Jetzt versuchen**. Als Ausfall zählt auch ein Stream, der 20 Sekunden lang stillsteht (bis zu 60 Sekunden, solange noch Daten ankommen); während einer Pause, im Hintergrund und bei AirPlay wird das nicht überwacht. Kommt das Netz oder der Tab zurück, beginnt ein neuer Versuch sofort.

#### Hotkeys
Steht eine Tastatur zur Verfügung, lässt sich zwischen den Sendern mit den Tasten „+/-“ zappen, die Taste „M“ schaltet den Ton ein bzw. stumm, die Taste „F“ startet und verlässt die Vollbildansicht, die Taste „S“ öffnet und schließt die Senderliste. Tastenkombinationen mit Strg/Cmd/Alt werden nicht abgefangen.

### Senderliste
| Gruppe | Sender |
| --- | --- |
| Öffentlich-Rechtliche | ARD, ZDF, ARTE, Phoenix, 3sat, RBB, NDR, WDR, BR, HR, MDR, SR, SWR, KiKa, info, neo |
| Nachrichten | tagesschau live, WELT, Euronews (deutsch) |
| Auslandssender | DW Englisch, CBS News |
| Musik | DasDing, DELUXE MUSIC, DELUXE DANCE, DELUXE RAP, Qello Concerts |
| Sonstige | Bundestag 1+2, muenchen.tv, ErzTV |

Die meisten Streams der Öffentlich-Rechtlichen sind **geo-gesperrt**: Außerhalb Deutschlands antworten sie mit „403 Access Denied“ oder leiten auf eine internationale Variante mit eingeschränktem Programm um (z.&nbsp;B. ARD, NDR, WDR, BR, HR, KiKa). Die Bundestag-Streams zeigen außerhalb der Übertragungen nur Hinweistafeln und liegen derzeit nur in 270p vor.

**Seit dem Jahreswechsel 2026/27** senden tagesschau24 und ARD alpha nicht mehr, ihre Streams zeigen nur noch eine Hinweistafel. Beide sind deshalb aus der Liste genommen. ZDFinfo und ZDFneo heißen jetzt info und neo und sind gemeinsame Sender von ARD und ZDF ([Übersicht bei DWDL](https://www.dwdl.de/nachrichten/105741/tagesschau24_one_und_ard_alpha_werden_ende_2026_eingestellt_/)). Dafür ist [tagesschau live](https://www.tagesschau.de/multimedia/livestreams) dazugekommen, das digitale Nachfolgeangebot der ARD: Es sendet nur mehrmals am Tag, dazwischen steht im Stream eine Hinweistafel. Rund um die Uhr laufen die ebenfalls neuen Nachrichtensender WELT und Euronews. Die Senderliste ist auf dem Stand vom 01.01.2027.

Die Senderliste steht als einfaches Objekt am Anfang der `index.html` und lässt sich dort direkt bearbeiten; die Reihenfolge der Einträge bestimmt die Reihenfolge der Knöpfe und der Zapp-Reihenfolge. Ein Sender kann statt einer URL auch eine Liste von URLs haben: Fällt die erste Quelle aus, probiert der Player automatisch die nächste. DELUXE DANCE und DELUXE RAP nutzen so zuerst die deutschen Samsung-TV-Plus-Streams und dann die 3Q-SDN-Streams, die je nach Standort nicht erreichbar sind. Weitere Streams findet man z.&nbsp;B. bei [iptv-org](https://iptv-org.github.io/).

#### Sender prüfen
`./sender-check.sh` prüft jeden Stream aus der `index.html` (bei mehreren Quellen je Sender alle): Antwortet die Adresse, ist ein Segment der ersten Qualitätsstufe abrufbar und kommen laufend neue Segmente nach? Ein eingefrorener Stream fällt damit auch dann auf, wenn der Server noch mit HTTP 200 antwortet. Alle Streams werden gleichzeitig geprüft, das dauert meist gut 10 Sekunden, bei Ausfällen bis zu zwei Minuten. Ein 403 ist wegen der Geo-Sperren nur aus Deutschland heraus aussagekräftig. Was inhaltlich läuft, erkennt das Skript nicht: Auch eine Hinweistafel gilt als laufender Stream. Es endet mit Exit-Code 1, sobald ein Stream nicht läuft.

### Selbst betreiben
Die `index.html` und den Ordner `pics` (für das Seitensymbol) auf einen beliebigen Webspace kopieren, mehr ist nicht nötig. Zum Ausprobieren auf dem eigenen Rechner genügt ein einfacher Webserver im Projektordner:

```sh
git clone https://github.com/Fake4d/Teleweb.git
cd Teleweb
python3 -m http.server 8000
```

Danach ist die Seite unter `http://localhost:8000` erreichbar.

### Technik
Eine einzelne `index.html` ohne Build-Schritt: [Bootstrap 5](https://getbootstrap.com/) und [hls.js](https://github.com/video-dev/hls.js) kommen per CDN (versionsgepinnt, mit Subresource Integrity), die Bedienlogik ist reines JavaScript ohne weitere Abhängigkeiten. Safari und iOS nutzen ihre native HLS-Wiedergabe, damit AirPlay funktioniert (hls.js schaltet die Fernwiedergabe dort ab), alle anderen Browser hls.js. Ist keiner der beiden Wege verfügbar (etwa weil das CDN nicht erreichbar ist), zeigt die Seite einen Hinweis statt still zu scheitern.
