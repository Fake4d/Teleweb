#!/bin/sh
# Prüft alle Streams aus index.html: Antwortet die Adresse, ist ein Videosegment
# abrufbar und läuft die Playlist weiter (oder ist der Stream eingefroren)?
#
# Aufruf:  ./sender-check.sh [pfad/zur/index.html]
#
# Alle Streams werden gleichzeitig geprüft: meist gut 10 Sekunden, bei Ausfällen bis zu zwei Minuten.
# Exit-Code 0: alle Streams laufen, 1: mindestens einer nicht.
#
# Hinweis: Viele Streams der Öffentlich-Rechtlichen sind geo-gesperrt. Von außerhalb
# Deutschlands antworten sie mit 403 oder leiten auf eine internationale Variante um,
# ein 403 ist also erst aus Deutschland heraus aussagekräftig.

set -u

DATEI="${1:-$(dirname "$0")/index.html}"
[ -r "$DATEI" ] || { echo "Datei nicht gefunden: $DATEI" >&2; exit 1; }

AGENT='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140 Safari/537.36'
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
trap 'exit 1' HUP INT TERM

# holen URL ZIELDATEI [curl-Optionen]: gibt "HTTP-Code endgültige-URL" aus
holen() {
	h_url=$1; h_ziel=$2; shift 2
	curl -sSL --compressed --max-time 10 -A "$AGENT" -o "$h_ziel" \
		-w '%{http_code} %{url_effective}' "$@" "$h_url" 2>/dev/null || echo ' 000'
}

# absolut BASIS VERWEIS: relativen Verweis aus einer Playlist auflösen
absolut() {
	basis=${1%%\?*}
	case "$2" in
		http://*|https://*) printf '%s' "$2" ;;
		//*) printf '%s' "${basis%%://*}:$2" ;;
		/*)  rest=${basis#*://}; printf '%s' "${basis%%://*}://${rest%%/*}$2" ;;
		*)   printf '%s' "${basis%/*}/$2" ;;
	esac
}

# stand DATEI: laufende Nummer des letzten Segments (0 = Playlist ohne Segmente)
stand() {
	tr -d '\r' < "$1" | awk -F: '
		/^#EXT-X-MEDIA-SEQUENCE:/ { nummer = $2 }
		/^[^#]/ { anzahl++ }
		END { print anzahl ? nummer + anzahl : 0 }'
}

ist_playlist() { head -n 1 "$1" | grep -q '#EXTM3U'; }

# pruefe URL ARBEITSDATEI: gibt "OK" oder den Grund des Fehlers aus
pruefe() {
	antwort=$(holen "$1" "$2"); code=${antwort%% *}; url=${antwort#* }
	case "$antwort" in *' 000') code=000 ;; esac
	case "$code" in
		200) ;;
		403) echo "403 – vermutlich Geo-Sperre (aus Deutschland prüfen)"; return ;;
		000) echo "keine Verbindung"; return ;;
		*)   echo "HTTP $code"; return ;;
	esac
	ist_playlist "$2" || { echo "keine HLS-Playlist"; return; }

	# Master-Playlist: mit der ersten Qualitätsstufe weitermachen
	if grep -q '^#EXT-X-STREAM-INF' "$2"; then
		stufe=$(tr -d '\r' < "$2" | sed -n '/^#EXT-X-STREAM-INF/,$p' | grep -m 1 '^[^#]')
		[ -n "$stufe" ] || { echo "Playlist ohne Qualitätsstufen"; return; }
		url=$(absolut "$url" "$stufe")
		antwort=$(holen "$url" "$2"); code=${antwort%% *}; url=${antwort#* }
		case "$antwort" in *' 000') code=000 ;; esac
		[ "$code" = 200 ] || { echo "Qualitätsstufe: HTTP $code"; return; }
		ist_playlist "$2" || { echo "Qualitätsstufe: keine HLS-Playlist"; return; }
	fi

	segment=$(tr -d '\r' < "$2" | grep '^[^#]' | tail -n 1)
	[ -n "$segment" ] || { echo "Playlist ohne Segmente"; return; }
	antwort=$(holen "$(absolut "$url" "$segment")" "$2.seg" -r 0-999)
	case "$antwort" in
		*' 000') echo "Segment: keine Verbindung"; return ;;
		200*|206*) 
			[ -s "$2.seg" ] || { echo "Segment ist leer"; return; }
			# Fehlerseiten mit HTTP 200 erkennen (HTML oder JSON statt Video)
			head -c 200 "$2.seg" | tr -d ' \t\r\n' | head -c 1 | grep -q '[<{]' && { echo "Segment ist kein Video"; return; } ;;
		*) echo "Segment: HTTP ${antwort%% *}"; return ;;
	esac

	grep -q '^#EXT-X-ENDLIST' "$2" && { echo "Stream ist beendet"; return; }
	vorher=$(stand "$2"); grund=''
	for versuch in 1 2 3 4 5; do
		sleep 5
		antwort=$(holen "$url" "$2.neu")
		case "$antwort" in
			*' 000') grund="Playlist bricht ab: keine Verbindung"; continue ;;
			200*) ;;
			*) grund="Playlist bricht ab: HTTP ${antwort%% *}"; continue ;;
		esac
		ist_playlist "$2.neu" || { grund="Playlist bricht ab: keine HLS-Playlist"; continue; }
		grep -q '^#EXT-X-ENDLIST' "$2.neu" && { echo "Stream ist beendet"; return; }
		[ "$(stand "$2.neu")" -gt "$vorher" ] && { echo "OK"; return; }
	done
	echo "${grund:-eingefroren (seit 25 s kein neues Segment)}"
}

# Senderliste aus index.html holen: alles zwischen "const SenderListe = {" und "};",
# je Quelle eine Zeile "URL Name".
LISTE=$(awk -v q="'" '
	/const SenderListe = [{]/ { an = 1; next }
	an && /^[ \t]*[}];/ { exit }
	!an || /^[ \t]*\/\// { next }
	{
		if (match($0, "^[ \t]*" q "[^" q "]+" q "[ \t]*:")) { split($0, teil, q); name = teil[2] }
		while (match($0, "https?://[^" q "]+")) {
			print substr($0, RSTART, RLENGTH), name
			$0 = substr($0, RSTART + RLENGTH)
		}
	}' "$DATEI")
[ -n "$LISTE" ] || { echo "Keine Sender gefunden in: $DATEI" >&2; exit 1; }

# Kein Pipe in die Schleife, damit ANZAHL nicht in einer Subshell verloren geht
ANZAHL=0
while read -r url name; do
	ANZAHL=$((ANZAHL + 1))
	host=${url#*://}
	printf '%s\n%s\n' "$name" "${host%%/*}" > "$TMP/$ANZAHL.info"
	pruefe "$url" "$TMP/$ANZAHL.m3u8" > "$TMP/$ANZAHL.status" &
done <<LISTE_ENDE
$LISTE
LISTE_ENDE
wait

FEHLER=0
i=1
while [ "$i" -le "$ANZAHL" ]; do
	status=$(cat "$TMP/$i.status")
	printf '%-14s %-58s %s\n' "$(sed -n 1p "$TMP/$i.info")" "${status:-Prüfung abgebrochen}" "$(sed -n 2p "$TMP/$i.info")"
	[ "$status" = "OK" ] || FEHLER=1
	i=$((i + 1))
done
exit $FEHLER
