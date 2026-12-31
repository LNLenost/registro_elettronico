# Mastercom API — contract notes

Registro "Mastercom" (mastercom, registroelettronico.com, MasterTraining srl).
App ufficiale: "Mastercom Studenti" / "Quaderno elettronico Mastercom".

**Fonte del contratto: Stypox/quadermas** (https://github.com/Stypox/quadermas,
GPLv3) — client Android open source che usa le stesse API dell'app ufficiale.
Contratto **confermato** dal codice sorgente (`extractor/*.java`), non
inferito. Nessuna credenziale, nessun bypass TLS.

## Architettura [confermato]

- Ogni scuola ha un sottodominio: `https://{api_url}.registroelettronico.com`
  (es. `rosmini-tn`, `salesianosanluca-bo`). L'utente fornisce `{api_url}` al
  login (come il codice scuola Argo).
- Lista scuole pre-scraped: `schools.json` nel repo quadermas.

## Autenticazione [confermato]

- `GET https://{api_url}.registroelettronico.com/mastercom/register_manager.php?user={user}&password={password}`
- Risposta: `{"auth": bool, "result": {"full_name": "..."}}`
- Cookie di sessione: `PHPSESSID` dal header `Set-Cookie`, da inviare su ogni
  chiamata successiva.

## Endpoint [confermato]

Base: `https://{api_url}.registroelettronico.com/mastercom/register_manager.php`

| Azione | Query | Risposta |
|---|---|---|
| `get_subjects` | — | `{"result": [{id, denominazione, ...}]}` (materie) |
| `get_grades_subject` | `id_materia={id}` | `{"result": [{valore, tipo, data, note, docente}]}` |
| `get_assignments_subject` | `id_materia={id}` | `{"result": [{data, docente, modulo, descrizione, assegnazioni}]}` |
| `get_timetable` | `data_inizio={epoch}&data_fine={epoch}` | orario lezioni |

Messaggero documenti (opzionale, usa cookie `messenger` casuale):
`POST /messenger/1.0/authentication` con body
`name={user}%40{api_url}.registroelettronico.com&certificate={password}`,
poi `GET /messenger/1.0/documents/{year_id}` e
`GET /messenger/1.0/messages/{file_id}/raw/attachment`.

## Gap

1. **Assenze** — nessun endpoint nel client quadermas; l'app ufficiale le
   mostra ma il path non è documentato in fonti pubbliche. Dashboard ship con
   voti + compiti/argomenti.
2. Campi precisi di `get_subjects` oltre `id`/`denominazione`: dal dummy data
   di quadermas (`meta/dummy_data`), etichettare con prudenza.
