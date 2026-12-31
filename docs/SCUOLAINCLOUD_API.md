# Scuola in Cloud API — reverse engineering notes

Registro/gestionale "Scuola in Cloud™" (scuolaincloud.com), app genitori `com.euroelectronicsgroup.scuolaincloud` (Android, Play Store) / `id6836697724` (iOS) — EURO ELECTRONICS GROUP SRL SEMPLIFICATA. Piattaforma SaaS per nidi, scuole dell'infanzia e cooperative (non una scuola superiore: target infanzia/nido).

**Verdict: contratto ricostruito per via statica dall'APK ufficiale v1.2.1 (fornito dall'utente, dicembre 2026).** Flutter/Dart AOT: base `https://scuolaincloud.com/api/v1`, login `POST /auth/login` (email/password/device) con Bearer + refresh, SPID via `/auth/spid/init|exchange`, ~50 path endpoint enumerati dal binario. **Blocco unico: header `X-Client-Key` obbligatorio il cui valore non è presente in chiaro nell'APK** (derivato/obfuscato a runtime) → live `401 MISSING_CLIENT_KEY`. Le sezioni precedenti documentano le superfici web prima dell'APK.

Nota storica: prima dell'APK l'analisi si era fermata alle superfici pubbliche (nessun wrapper open source, mirror assenti). Sonda live 2026-12-31: `GET /api/v1/schools` senza header → 401 `MISSING_CLIENT_KEY`; `POST /api/v1/auth/login` senza body → 422 (endpoint attivo). Con User-Agent browser la 403 "Automated access is not permitted" diventa 401/422: il WAF filtra solo l'UA di default di curl.

Fonti: sonde HTTP dirette su `scuolasantanna.scuolaincloud.com` (sola lettura, nessuna credenziale, nessuna chiamata autenticata) + listing Play Store/App Store/chrome-stats + pagine pubbliche del sito (changelog, docs, portfolio venditore). Etichette **confermato** = osservato letteralmente nelle sonde/listing; **inferito** = dedotto, fonte indicata.

## Architettura [confermato]

- Backend: **Laravel** (asset Vite `build/assets/app-*.js`, Filament admin v3.3.54, `/css/filament/...` nelle pagine) — sonda su `scuolasantanna.scuolaincloud.com`
- Ogni scuola ha un **sottodominio dedicato**: `https://{scuola}.scuolaincloud.com` (es. `scuolasantanna`, `scuolainfanziamarani`) — hosting nginx, HSTS preload
- Broadcasting: **Laravel Echo** (`/js/filament/filament/echo.js` caricato dal pannello) — push realtime nel pannello web; il canale per l'app mobile è **inferito** ma non verificato
- Sessione/token: **Laravel Sanctum** attivo — `GET /sanctum/csrf-cookie` risponde `204` con cookie `XSRF-TOKEN` (sonda, nessun account)

## Autenticazione [confermato per superfici, inferito per flusso API]

Due modalità dichiarate ufficialmente (App Store listing + changelog v9.2.1 "accesso tramite SPID"):

1. **SPID** (identità digitale italiana) per i genitori nell'app [confermato — listing]
2. **Credenziali fornite dalla scuola** (email + password) [confermato — listing]

Il pannello web scuola (Filament) usa login email/password + cookie di sessione Laravel + CSRF token [confermato — sonda `/login`]. La documentazione tecnica (`/docs`) richiede inoltre un **codice gestionale** della scuola [confermato — sonda]. Parametri del form docs: `email`, `password`, `codice gestionale`, "Ricordami per 7 giorni" [confermato — sonda]. I parametri esatti del login dell'app mobile (endpoint, payload, token restituito) sono **sconosciuti** — inferito: Sanctum con token personali o cookie di sessione SPA [inferito — presenza di `/sanctum/csrf-cookie`].

## Servizi dati disponibili (dichiarati lato prodotto) [confermato — App Store + changelog]

Nomi funzionali, non endpoint:

| Servizio | Note |
|---|---|
| Presenze/assenze | orari arrivo/partenza, giustificazione assenze (annullabile, v9.2.0), richieste pasti speciali con certificato medico |
| Diario | attività e comunicazioni quotidiane delle insegnanti |
| Logbook | attività, pasti, sonnellini (nido) |
| Mensa | menù e diete speciali |
| Comunicazioni/notizie | avvisi, circolari, calendario eventi |
| Messaggi | chat privata con segreteria/insegnanti, allegati |
| Documenti | circolari, attestati, PDF scaricabili |
| Autorizzazioni/moduli | compilazione e firma digitale dei moduli |
| Sondaggi | questionari della scuola |
| Album fotografici | con gestione consensi (v9.1.8) |
| Biblioteca, appuntamenti | |
| Multi-scuola | più figli/scuole in un solo account |
| Notifiche push | |

Altri sistemi integrati (portfolio venditore): fatturazione elettronica, flussi SIDI, iscrizioni online, autenticazione SPID [confermato — euroelectronicsgroup.com/portfolio].

## Endpoint

### Da APK v1.2.1 (analisi statica, stringhe Dart AOT di libapp.so) [confermato]

Base: `https://scuolaincloud.com/api/v1`. Costante `/api/v1` + `scuolaincloud.com` nel binario; `_initBaseUrl`/`stored_base_url` suggeriscono override per scuola. Autenticazione: `POST /auth/login` body `{email, password, device_name, device}` → `access_token`/`token_type`/`expires_in` (Bearer); `POST /auth/refresh`, `POST /auth/logout`; SPID: `POST /auth/spid/init` + `POST /auth/spid/exchange`. Ogni chiamata richiede header **`X-Client-Key`** (valore non estratto).

Path enumerati: `/children`, `/attendance`, `/attendance/absence`, `/attendance/summary`, `/diary/entries`, `/news`, `/calendar`, `/documents`, `/modulistica` (+`upload-file`, `upload-signature`), `/messages/conversations`, `/notifications` (+`unread-count`, `read-all`), `/photo-albums`, `/appointments` (+`slots`, `book`), `/fees`, `/invoices`, `/satispay-payments`, `/sepa-mandates`, `/authorized-persons`, `/profile/edit`, `/sondaggi`.

### Superfici web (sonde precedenti) [confermato]

**Nessun endpoint API pubblico sul web.** Sonde negative (404): `/api`, `/api/v1`, `/api/user`, `/api/v1/user`, `/api/login` sul sottodominio scuola.

## Gap principali

1. **Path degli endpoint API** — ignoti; nessuna API doc pubblica, nessun wrapper esistente
2. **Formato richiesta/risposta** — ignoto (JSON presumibile, inferito dallo stack Laravel)
3. **Meccanismo token dell'app** — Sanctum presente, uso effettivo non verificato
4. **APK** — non scaricabile da mirror pubblici; unica via: estrazione da dispositivo con l'app installata (fuori dal perimetro di questo task)
5. **Broadcasting/realtime** — Echo lato web confermato, canali app ignoti

## Fonti

- Sonde HTTP dirette (curl, dicembre 2026): `scuolasantanna.scuolaincloud.com` (`/`, `/login`, `/docs`, `/changelog`, `/sanctum/csrf-cookie`, `/api*`)
- Play Store: https://play.google.com/store/apps/details?id=com.euroelectronicsgroup.scuolaincloud
- App Store: https://apps.apple.com/us/app/scuola-in-cloud/id6836697724
- chrome-stats (dati download/versioni): https://chrome-stats.com/d/com.euroelectronicsgroup.scuolaincloud
- Portfolio venditore: https://euroelectronicsgroup.com/portfolio
- Nessun repo/gist riutilizzabile: nessun wrapper Scuola in Cloud trovato su GitHub (query effettuate su wrapper registro elettronico italiani — i repo esistenti coprono Argo, Classeviva, Axios, Didup)
