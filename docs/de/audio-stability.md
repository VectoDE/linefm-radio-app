# Stabile Wiedergabe und Wecker

English version: [docs/en/audio-stability.md](../en/audio-stability.md).

## Wecker bei laufendem Radio

Beim Klingeln holt sich der Weckton unter Android kurz den Audiofokus und erlaubt anderen Apps, leiser weiterzuspielen. Das laufende Radio wird dabei auf 30 % abgesenkt. Danach startet die App den Wecksender und beendet den Weckton, sobald der Sender spielt.

Mit dem Start des Senders holt sich die App den Audiofokus selbst zurück. Android meldet in diesem Fall das Ende der Absenkung nicht. Die App hebt die Absenkung deshalb bei jedem Start eines Streams selbst auf. Der Wecksender spielt so mit der eingestellten Weckerlautstärke und nicht dauerhaft auf 30 %.

Spielt der Stream nicht, klingelt der Weckton weiter. Niemand verschläft wegen eines stummen Senders.
