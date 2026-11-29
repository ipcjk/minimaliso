# SSH-Zugang per Public Key

Lege deinen oeffentlichen SSH-Schluessel als `*.pub` in dieses Verzeichnis,
zum Beispiel `admin.pub`. Beim ISO-Bau werden alle gueltigen `.pub`-Dateien
in `/root/.ssh/authorized_keys` des Live-Systems uebernommen.

Private Schluessel bleiben auf deinem Rechner und gehoeren niemals hierher.
Die `.gitignore` ignoriert alle eigenen Dateien in diesem Verzeichnis.
Auch Public Keys koennen ueber ihren Kommentar Namen oder E-Mail-Adressen
verraten. Veröffentliche sie nur bewusst.
