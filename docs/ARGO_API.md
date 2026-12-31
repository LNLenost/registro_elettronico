# Argo ScuolaNext / Famiglia API — reverse engineering notes

Registro elettronico Argo (argoscuolanext.it), app famiglia `Argo Famiglia` / `it.argosoft.didup.famiglia.new`.

Contratto ricostruito **solo da fonti pubbliche** (wrapper open source su GitHub): niente credenziali personali, niente bypass TLS, nessuna chiamata con account reali. Ogni dato riporta fonte + etichetta **confermato** (presente letteralmente nel codice di ≥1 wrapper) o **inferito** (dedotto, fonte indicata). Crediti in fondo.

Esistono **due API diverse** — importante non confonderle:

1. **ScuolaNext REST "classica"** (`/famiglia/api/rest/`) — usata da app famiglia legacy e da quasi tutti i wrapper. Header-based.
2. **App Famiglia "nuova"** (`/appfamiglia/api/rest/`) — usata dall'app Android attuale. OAuth2 PKCE + Bearer.

## API 1 — ScuolaNext REST classica

### Transport [confermato — veetaw, agazza, hearot, Fede-26]

- Base: `https://www.portaleargo.it/famiglia/api/rest/<metodo>`
- Metodo: `GET`, query: `_dc=<millisecondi>` (cache-buster) + parametri specifici (es. `datGiorno=YYYY-MM-DD`)
- Success = HTTP 200; body JSON; la maggior parte dei servizi ritorna `{"dati": [...]}`

### Headers

| Header | Valore | Quando | Etichetta |
|---|---|---|---|
| `x-key-app` | `ax6542sdru3217t4eesd9` | sempre | confermato [veetaw, agazza] |
| `x-version` | `2.0.2` | sempre | confermato [veetaw, agazza] |
| `user-agent` | UA Chrome desktop (es. `Mozilla/5.0 (Windows NT 10.0; WOW64) ... Chrome/57.0.2987.133 Safari/537.36`) | sempre | confermato [veetaw, agazza] |
| `x-cod-min` | codice scuola Argo | sempre | confermato [veetaw, agazza] |
| `x-user-id` | username | solo `login` | confermato [veetaw, agazza] |
| `x-pwd` | password | solo `login` | confermato [veetaw, agazza] |
| `x-auth-token` | token dal login | dopo login | confermato [veetaw, agazza] |
| `x-prg-alunno` | `prgAlunno` da `schede` | dopo login | confermato [veetaw, agazza] |
| `x-prg-scuola` | `prgScuola` da `schede` | dopo login | confermato [veetaw, agazza] |
| `x-prg-scheda` | `prgScheda` da `schede` (default `"1"`) | dopo login | confermato [veetaw] |

### Login

`GET .../login` con header `x-user-id`/`x-pwd`. Risposta [confermato — agazza, veetaw]:

```json
{ "token": "<auth token>", "tipoUtente": "G" }
```

`tipoUtente`: `G` = genitore [confermato per G — agazza; altri valori inferito].

### Schede (profilo + chiavi sessione)

`GET .../schede` → array, primo elemento [confermato — agazza]:

```json
{
  "prgAlunno": 12345, "prgScheda": 1, "prgScuola": 1,
  "alunno": { "nome": "...", "cognome": "...", "codiceFiscale": "...", "dataNascita": "..." },
  "prgClasse": 5, "desDenominazione": "3A", "desCorso": "A",
  "desScuola": "...", "desSede": "...", "codMin": "SGxxxxx",
  "annoScolastico": { "annoInizio": "...", "annoFine": "..." },
  "abilitazioni": { ... }
}
```

Campi `alunno` interni (nome/cognome/CF/dataNascita): confermati come contenitore, nomi campo interni **inferito** da commenti [agazza] e modelli [veetaw].

### Servizi dati [confermato — veetaw, agazza, Fede-26]

| Metodo | Contenuto | Note |
|---|---|---|
| `oggi` | riepilogo giornata (argomenti) | `?datGiorno=YYYY-MM-DD` |
| `votigiornalieri` | voti giornalieri | |
| `votiscrutinio` | voti scrutini/pagella | |
| `assenze` | assenze/ritardi/uscite | |
| `notedisciplinari` | note disciplinari | |
| `compiti` | compiti assegnati | |
| `argomenti` | argomenti lezioni | |
| `promemoria` | promemoria/annotazioni | |
| `orario` | orario settimanale | |
| `docenticlasse` | docenti della classe | |
| `bacheca` | comunicazioni circolari | **inferito** (endpoint citato nella community, non in questi 3 wrapper — da verificare) |

### Formati risposta (field-level)

**votigiornalieri** — elemento di `dati` [confermato — veetaw vote.dart, Fede-26, agazza NOTES-IT.md]:

```json
{
  "datGiorno": "2019-03-14",
  "desMateria": "MATEMATICA",
  "codVoto": "8½",
  "decValore": 8.5,
  "desProva": "Scritta",
  "desCommento": "...",
  "docente": "ROSSI MARIO",
  "codVotoPratico": "S"
}
```

`codVotoPratico`: `N` orale, `P` pratico, `S` scritto [confermato — agazza NOTES-IT.md, Fede-26].

**assenze** — elemento di `dati` [confermato — veetaw absence.dart, agazza NOTES-IT.md]:

```json
{
  "datAssenza": "2019-03-14",
  "codEvento": "A",
  "numOra": 3,
  "flgDaGiustificare": true,
  "registrataDa": "ROSSI MARIO",
  "oraAssenza": "08:15"
}
```

`codEvento`: `A` assenza, `I` ritardo, `U` uscita anticipata [confermato — agazza NOTES-IT.md]. `oraAssenza` presente solo per ritardi/permessi (usare `isset`) [confermato — agazza].

**compiti** — elemento di `dati` [confermato — Fede-26]:

```json
{
  "datGiorno": "2019-03-14",
  "desMateria": "MATEMATICA",
  "desCompiti": "...",
  "datCompiti": "2019-03-20",
  "datCompitiPresente": true
}
```

**promemoria** — elemento di `dati` [confermato — Fede-26]: `{ "datGiorno": "...", "desAnnotazioni": "..." }`

**oggi** — elemento di `dati` con `dati.desMateria` / `dati.desArgomento` [confermato — Fede-26].

## API 2 — App Famiglia nuova (app Android attuale)

### Transport [confermato — salvatore-abello/argofamiglia]

- Base: `https://www.portaleargo.it/appfamiglia/api/rest/`
- Metodo: `POST`, body JSON
- `ARGO_CLIENT_VERSION`: `1.9.3`
- UA: Chrome desktop Windows

### Autenticazione — OAuth2 Authorization Code + PKCE

Costanti [confermato — argofamiglia auth.py]:

- Auth: `https://auth.portaleargo.it/oauth2/auth`
- Token: `https://auth.portaleargo.it/oauth2/token`
- SSO login: `https://www.portaleargo.it/auth/sso/login`
- `client_id`: `72fd6dea-d0ab-4bb9-8eaa-3ac24c84886c`
- `redirect_uri`: `it.argosoft.didup.famiglia.new://login-callback`
- `scope`: `openid offline profile user.roles argo`
- `code_challenge_method`: `S256`

Flow [confermato — argofamiglia auth.py]:

1. `GET /oauth2/auth` con `response_type=code`, `prompt=login`, `state`, `code_challenge` (S256) → redirect contiene `login_challenge=<hex>`
2. `POST /auth/sso/login` con:

```json
{ "challenge": "<login_challenge>", "client_id": "72fd6dea-...",
  "prefill": "true", "famiglia_customer_code": "<codice scuola>",
  "username": "...", "password": "...", "login": "true" }
```

3. Seguire i redirect (no auto-follow) finché `Location` contiene `code=<...>`
4. `POST /oauth2/token` con `grant_type=authorization_code`, `code`, `redirect_uri`, `code_verifier`, `client_id` → `access_token` + `refresh_token`
5. Refresh: `POST /oauth2/token` con `grant_type=refresh_token`, `refresh_token`, `scope`, `redirect_uri`, `client_id`

### Sessione app

`POST appfamiglia/api/rest/login` [confermato — argofamiglia auth.py], headers: `Authorization: Bearer <access_token>` + UA. Body:

```json
{ "clientID": "<random>", "lista-x-auth-token": "[]",
  "x-auth-token-corrente": "null", "lista-opzioni-notifiche": "{}" }
```

Risposta: `{"data": [{"token": "<x-auth-token>"}]}` [confermato].

Headers per tutti i servizi successivi [confermato — argofamiglia argofamiglia.py]:

```
Content-Type: Application/json
Authorization: Bearer <access_token>
Accept: Application/json
x-cod-min: <codice scuola>
x-auth-token: <token dal passo 5>
```

### Servizi dati [confermato — argofamiglia argofamiglia.py]

| Metodo (POST) | Body | Contenuto |
|---|---|---|
| `dashboard/dashboard` | `{"dataultimoaggiornamento": "YYYY-MM-DD HH:MM:SS", "opzioni": "<JSON string di flag>"}` | **tutto in uno**: voti, assenze, compiti, note, orario, comunicazioni, ecc. |
| `dashboard/aggiornadata` | `{"dataultimoaggiornamento": "..."}` | delta dall'ultimo aggiornamento |
| `downloadallegatobacheca` | `{"uid": "<UID>"}` → `{"url": "..."}` | download allegato comunicazioni |
| `presavisioneadesione` | `{"prgMessaggio": "<UID>", "presaVisione": "S"}` → `{"success": bool}` | presa visione comunicazioni |

`dashboard/dashboard` risposta: `{"data": {"dati": [{"registro": [{"materia": ..., "compiti": [{"compito": "...", "dataConsegna": "..."}]}], ...}]}}` [confermato per il percorso `data.dati[0].registro[].compiti[].compito/dataConsegna` — argofamiglia `getCompitiByDate`].

Flag `opzioni` (server-echoed feature flags) [confermato — argofamiglia CONSTANTS.py]: `VALUTAZIONI_GIORNALIERE`, `VALUTAZIONI_PERIODICHE`, `ASSENZE_PER_DATA`, `COMPITI_ASSEGNATI`, `ARGOMENTI_LEZIONE`, `NOTE_DISCIPLINARI`, `ORARIO_SCOLASTICO`, `PROMEMORIA_CLASSE`, `DOCENTI_CLASSE`, `GIUSTIFICAZIONI_ASSENZE`, `TASSE_SCOLASTICHE`, `PAGELLE_ONLINE`, ecc. (lista completa nel sorgente).

Struttura interna completa di `dashboard` (dove stanno esattamente voti/assenze/note dentro `dati[0]`): **inferito** — il wrapper usa solo il ramo `registro[].compiti`; il resto va dedotto dai flag + nomi campo analoghi alla API 1. Verificare live con account di test.

## Note di implementazione

- La API 1 è la più semplice per un client Flutter: GET + headers, no OAuth. La API 2 è quella dell'app attuale e ha refresh token (sessioni lunghe).
- Token API 1 scadono (durata non documentata pubblicamente — **gap**).
- `x-key-app` `ax6542sdru3217t4eesd9` è la chiave dell'app ufficiale, pubblica in decine di wrapper dal 2017.

## Gap principali

1. Struttura completa della risposta `dashboard/dashboard` (API 2) oltre a `registro[].compiti` — non documentata nei wrapper pubblici.
2. Endpoint `bacheca`/comunicazioni della API 1 — citato ma non implementato nei 3 wrapper analizzati.
3. Durata/refresh del token API 1.
4. Altri valori di `tipoUtente` oltre `G`.
5. Gestione errori (codici HTTP/body di errore) — i wrapper fanno solo check `!= 200`.

## Crediti

Contratto ricostruito dai seguenti progetti pubblici:

- https://github.com/veetaw/argo-scuolanext-dart (Dart; headers, chiave, endpoints, modelli voto/assenze)
- https://github.com/agazza/ArgoScuolaNext-API (PHP; headers, login, schede, decodifiche codEvento/codVotoPratico)
- https://github.com/salvatore-abello/argofamiglia (Python; API 2: OAuth2 PKCE, appfamiglia endpoints, dashboard opzioni)
- https://github.com/Fede-26/argoscuolanext-client (Python CLI; field-level compiti/promemoria/oggi)
- https://github.com/hearot/ArgoScuolaNext (Python; riferimento API 1)

Contratto API: fatti/interoperabilità. Il codice di questo client è scritto da zero per questo progetto.
