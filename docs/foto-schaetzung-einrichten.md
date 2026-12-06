# Foto + Beschreibung einrichten

Mit **Foto + Beschreibung** trackst du Essen ohne Barcode, zum Beispiel ein
Schokocroissant vom Bäcker. Du machst ein Foto, schreibst optional dazu, was du
weißt („vom Bäcker, eher groß“), und Claude schätzt Gewicht, Kalorien und
Makros mit einer Spanne. Du prüfst die Werte im Formular für eigene
Lebensmittel und speicherst. Danach findest du das Lebensmittel bei deinen
eigenen Lebensmitteln und kannst es mit einem Tipp wieder eintragen.

## Wie es zusammenhängt

```
iPhone-App ──(Foto + Text, Publishable Key)──▶ Supabase Edge Function "estimate-food"
                                                    │  (Anthropic-Schlüssel als Secret)
                                                    ▼
                                               Claude API
```

- Der **Anthropic-Schlüssel** liegt nur in Supabase als Secret. Er kommt nie in
  die App, nie in die `.env` und nie in einen Chat.
- Die App kennt nur die **Project URL** und den **Publishable Key** deines
  eigenen Supabase-Projekts. Beide sind dafür gedacht, in Apps zu stehen.
- Die bestehende Supabase-Anbindung für die Lebensmittelsuche
  (`SUPABASE_PROJECT_URL`, `SUPABASE_PROJECT_ANON_KEY`) bleibt unverändert.

## 1. Anthropic-Schlüssel holen

1. Auf [console.anthropic.com](https://console.anthropic.com) ein Konto anlegen.
2. Unter **Billing** ein kleines Guthaben aufladen (5 € reichen lange).
3. Unter **Settings → Limits** ein monatliches Ausgabelimit setzen, z. B. 10 €.
4. Unter **API Keys → Create Key** einen Schlüssel erstellen und sicher ablegen
   (Passwort-Manager). Er wird nur einmal angezeigt.

## 2. Funktion in Supabase anlegen

Alles passiert im Browser, du brauchst kein Terminal.

1. [supabase.com/dashboard](https://supabase.com/dashboard) öffnen und dein
   Projekt wählen.
2. Links auf **Edge Functions** klicken, dann **Deploy a new function → Via
   Editor**.
3. Als Namen genau `estimate-food` eintragen.
4. Den gesamten Beispielcode im Editor löschen und den Inhalt von
   [`supabase/functions/estimate-food/index.ts`](../supabase/functions/estimate-food/index.ts)
   hineinkopieren. Auf GitHub geht das am einfachsten über den Button **Copy raw
   file** oben rechts in der Dateiansicht.
5. Unten auf **Deploy function** klicken und 10 bis 30 Sekunden warten.

## 3. JWT-Prüfung ausschalten

Der Publishable Key (`sb_publishable_…`) ist kein JWT. Supabase würde ihn sonst
mit „401 Invalid JWT“ abweisen, bevor die Funktion überhaupt läuft. Die Funktion
prüft den Key stattdessen selbst und lässt nur Aufrufe mit den Keys deines
Projekts durch.

1. In **Edge Functions** auf `estimate-food` klicken.
2. Im Tab **Details** den Schalter für die JWT-Prüfung („Verify JWT“ bzw.
   „Enforce JWT Verification“) ausschalten.
3. Speichern.

## 4. Anthropic-Schlüssel als Secret setzen

1. Links **Edge Functions → Secrets** öffnen.
2. Bei **Key** `ANTHROPIC_API_KEY` eintragen, bei **Value** deinen Schlüssel aus
   Schritt 1.
3. **Save** klicken.

Optional kannst du mit einem zweiten Secret `ANTHROPIC_MODEL` ein anderes
Claude-Modell wählen. Ohne dieses Secret nimmt die Funktion `claude-opus-5-5`.

## 5. Funktion testen

1. In **Edge Functions → estimate-food** auf **Test** klicken.
2. Methode **POST**.
3. Unter **Headers** einen Header `apikey` mit deinem Publishable Key anlegen.
4. Als **Body**:
   ```json
   { "description": "Ein Schokocroissant vom Bäcker", "language": "de" }
   ```
5. **Send Request**. Nach einigen Sekunden kommt eine Antwort mit `estimate`,
   Gewicht, kcal und Makros.

Mögliche Fehler:

| Antwort | Bedeutung |
|---|---|
| `401 Invalid JWT` | JWT-Prüfung ist noch an (Schritt 3). |
| `{"error":"unauthorized"}` | Falscher oder fehlender `apikey`-Header. |
| `{"error":"missing_anthropic_key"}` | Secret fehlt oder ist falsch benannt (Schritt 4). |
| `{"error":"anthropic_auth"}` | Der Anthropic-Schlüssel ist ungültig. |
| `{"error":"anthropic_billing"}` | Kein Guthaben im Anthropic-Konto. |

Unter **Logs** der Funktion siehst du Statuscodes. Foto und Text werden nicht
geloggt.

## 6. App konfigurieren

In der `.env` im Projektordner zwei Zeilen ergänzen (die bestehenden Zeilen
bleiben, wie sie sind):

```
ESTIMATE_SUPABASE_URL="https://<dein-projekt>.supabase.co"
ESTIMATE_SUPABASE_KEY="sb_publishable_…"
```

Danach im Terminal im Projektordner:

```sh
dart run build_runner build --delete-conflicting-outputs
```

Das erzeugt `lib/core/utils/env.g.dart` neu. Dann wie gewohnt in Xcode bauen
und auf das iPhone laden.

## 7. In der App benutzen

1. **Essen hinzufügen** öffnen, oben rechts auf das Menü **⋮** tippen.
2. **Foto + Beschreibung** wählen. Der Eintrag erscheint nur, wenn Schritt 6
   erledigt ist.
3. Foto machen oder aus der Galerie wählen, optional eine Beschreibung
   ergänzen, **Schätzen** tippen.
4. Die Schätzung mit Spannen prüfen und **Prüfen und speichern** tippen.
5. Im Formular Werte anpassen (Gewicht, kcal, Makros) und speichern. Das Foto
   wird zum Bild des Lebensmittels, „Für das nächste Mal speichern“ ist an.
6. In der Detailansicht die Menge wählen und eintragen.

Beim nächsten Croissant suchst du einfach nach dem Namen oder findest es bei
deinen eigenen Lebensmitteln.

## Kosten

Pro Schätzung fällt eine Anfrage an die Claude API an. Mit `claude-opus-5-5`
kostet ein Foto grob wenige Cent. Das Ausgabelimit aus Schritt 1 schützt vor
Überraschungen.
