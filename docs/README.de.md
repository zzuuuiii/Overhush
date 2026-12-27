<p align="right"><a href="../README.md">English</a> | Deutsch</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../images/icon-dark.png">
    <img src="../images/icon-light.png" width="128" alt="Overhush-Symbol">
  </picture>
</p>

<h1 align="center">Overhush</h1>

<p align="center">
  Blendet die blaue Anzeige „Umgehen von Schutzfunktionen für System und Apps“<br>
  in der Menüleiste ab macOS 27.3 aus.
</p>

<p align="center">
  <a href="https://github.com/zzuuuiii/Overhush/releases/latest/download/Overhush.dmg"><b>Overhush herunterladen</b></a> (DMG, ab macOS 27.3)
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../images/menu-bar-dark.png">
    <img src="../images/menu-bar-light.png" width="560" alt="Die Menüleiste mit Live-Aktivität, nur mit Symbol und ohne Anzeige">
  </picture>
</p>

Seit macOS 27.3 steht in der Menüleiste ein blaues Symbol mit einer Zahl, solange eine App deinen Mac steuern darf. Läuft eine Fensterverwaltung oder ein Tastatur-Werkzeug, ist das immer. In den Systemeinstellungen lässt sich die Live-Aktivität pro App ausschalten, dann erscheint aber ein kleines Symbol, und dafür hat macOS keinen Schalter.

Mit Overhush wählst du selbst: nichts, nur das kleine Symbol oder die Live-Aktivität wie bisher. Das gilt auch für Apps, die du später installierst.

## Installieren

1. Lade `Overhush.dmg` und zieh Overhush in den Ordner „Programme“.
2. Öffne Overhush. Weil es nicht von Apple beglaubigt ist, blockiert macOS den ersten Start. Klick dann unter Systemeinstellungen > Datenschutz & Sicherheit auf „Trotzdem öffnen“.
3. Klick in Overhush auf „Erlauben …“ und bestätige die zwei Fenster danach. Overhush bekommt nur Zugriff auf genau diese zwei Einstellungen von macOS. Es braucht weder vollen Festplattenzugriff noch selbst die Freigabe zum Umgehen der Schutzfunktionen.

Danach läuft Overhush im Hintergrund, ohne Symbol im Dock oder in der Menüleiste, und startet bei der Anmeldung mit. Zum Ändern öffnest du es noch einmal.

## Bevor du sie ausblendest

Die Anzeige sagt dir, wann eine App deinen Mac steuert. Blendest du sie aus, merkst du es auch nicht, wenn eine App das tut, der du nicht vertraust. Overhush ändert keine Rechte. Welche Apps es dürfen, steht unter Systemeinstellungen > Datenschutz & Sicherheit > Umgehen von Schutzfunktionen für System und Apps.

## Fragen

**Warum blockiert macOS den ersten Start?** Overhush ist nicht beglaubigt. Das macht Apple nur für Mitglieder seines Entwicklerprogramms, und das kostet 99 Dollar im Jahr. Du musst es nur einmal erlauben. Der ganze Quellcode liegt hier, du kannst ihn prüfen oder die App selbst bauen.

**Das Symbol erscheint kurz.** Nach der Anmeldung ist es ein paar Sekunden zu sehen, weil macOS Overhush erst nach der Menüleiste startet. Nutzt eine neue App die Freigabe zum ersten Mal, ist es nach ein bis zwei Sekunden weg.

**Nach einem macOS-Update geht es nicht mehr.** Apple bietet dafür keinen offiziellen Weg, deshalb kann ein Update es kaputt machen. Das Einstellungsfenster zeigt, wenn macOS eine Änderung ablehnt. Schreib dann bitte ein Issue mit deiner macOS-Version.

**Blendet es auch die Anzeige für Mikrofon oder Bildschirmaufnahme aus?** Nein.

**Wie werde ich es los?** Wähle zuerst „Live-Aktivität“, damit alles wieder ist wie vorher. Schließ dann das Fenster und leg Overhush in den Papierkorb.

## Datenschutz

Overhush sammelt nichts. Die einzige Anfrage ins Netz geht einmal am Tag an GitHub: ob es eine neue Version gibt, die dann von selbst installiert wird. Das lässt sich in den Einstellungen abschalten.

## Selbst bauen

```sh
./build.sh                # bauen und in /Applications installieren
./build.sh --no-install   # nur bauen, erzeugt auch Overhush.dmg
```

Braucht Xcode 27.3. Ohne Zertifikat wird die App ad hoc signiert und aktualisiert sich nicht selbst. Veröffentlichte Versionen werden auf GitHub gebaut und signiert (`.github/workflows/release.yml`).

## Dank

Wie sich das Symbol zuverlässig ausblenden lässt, haben [Disbar](https://github.com/stuible/disbar) (MIT) und die dort Genannten herausgefunden. Disbar kann mehr, zum Beispiel die Anzeige nur für Apps zeigen, denen du nicht vertraust.

## Lizenz

MIT
