# Stabile Wiedergabe und Wecker

English version: [docs/en/audio-stability.md](../en/audio-stability.md).

## Wecker bei laufendem Radio

Beim Klingeln holt sich der Weckton unter Android kurz den Audiofokus und erlaubt anderen Apps, leiser weiterzuspielen. Das laufende Radio wird dabei auf 30 % abgesenkt. Danach startet die App den Wecksender und beendet den Weckton, sobald der Sender spielt.

Mit dem Start des Senders holt sich die App den Audiofokus selbst zurück. Android meldet in diesem Fall das Ende der Absenkung nicht. Die App hebt die Absenkung deshalb bei jedem Start eines Streams selbst auf. Der Wecksender spielt so mit der eingestellten Weckerlautstärke und nicht dauerhaft auf 30 %.

Spielt der Stream nicht, klingelt der Weckton weiter. Niemand verschläft wegen eines stummen Senders.

## Android Auto: Sprachsteuerung, kein Autoplay, keine Einblendungen

- Sprachsteuerung: Die App bietet dem Assistenten `playFromSearch` und `playFromMediaId` an. „Spiele LINEFM“ ohne Sendernamen startet den zuletzt gehörten oder den ersten Sender.
- Kein Autoplay: Das Verbinden mit dem Auto und das Durchblättern der Senderliste starten nichts. Die Autoplay-Einstellung greift erst, wenn die App auf dem Telefon im Vordergrund ist.
- Keine Einblendungen im Auto: Android Auto zeigt auf dem Autodisplay nur Benachrichtigungen von Messaging-Apps. Die Wecker-Benachrichtigung bleibt auf dem Telefon, der Wechsel zum Wecksender zeigt im Auto nur den neuen Sender in der Wiedergabeansicht.

Die Prüfung am Desktop Head Unit (DHU) mit Belegen steht noch aus.
