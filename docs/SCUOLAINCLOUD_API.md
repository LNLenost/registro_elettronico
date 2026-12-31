# Scuola in Cloud API — reverse engineering notes

Registro/gestionale "Scuola in Cloud™" (scuolaincloud.com), app genitori `com.euroelectronicsgroup.scuolaincloud` (Android, Play Store) / `id6836697724` (iOS) — EURO ELECTRONICS GROUP SRL SEMPLIFICATA. Piattaforma SaaS per nidi, scuole dell'infanzia e cooperative (non una scuola superiore: target infanzia/nido).

**Verdict: contratto API NON ricostruibile da fonti pubbliche.** Nessun wrapper/lib open source esiste per Scuola in Cloud (GitHub, ricercato). L'APK ufficiale non è presente su alcun mirror pubblico (APKMirror, APKPure, APKCombo: assente o 403; app con ~68 download al 2026-10 [chrome-stats]), quindi l'analisi statica dell'APK non è stata possibile. Gli host `api.scuolaincloud.com` e `apk.scuolaincloud.com` esistono ma sono wildcard catch-all che servono la landing page di marketing, non un'API. Ciò che segue è tutto ciò che l'analisi statica delle superfici pubbliche (sito, portali scuola, header HTTP) ha confermato.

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

**Nessun endpoint API pubblico confermato.** Sonde negative (404): `/api`, `/api/v1`, `/api/user`, `/api/v1/user`, `/api/login` sul sottodominio scuola [confermato — sonda]. Gli endpoint dell'app mobile non sono enumerabili senza l'APK o un account — entrambi fuori portata per i vincoli del task.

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
