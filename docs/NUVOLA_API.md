# Nuvola / SissiWeb API — reverse engineering notes

Registro elettronico Nuvola (Madisoft S.p.A.), brand famiglia SissiWeb ("Nuvola di SissiWeb"), app studenti `sissiuno` / Nuvola app.

Metodo: solo analisi statica di wrapper/lib open source pubblici e pagine web pubbliche. Niente credenziali personali, niente bypass TLS, niente chiamate con account reali. Fonti usate come riferimento del contratto, citate per ogni dato e in fondo al documento.

## Naming e dominio (chiarimento)

- **Nuvola** è il registro elettronico di Madisoft S.p.A.; SissiWeb è la famiglia prodotti Madisoft per le scuole, quindi "Nuvola di SissiWeb" = Nuvola Madisoft. [`fonte: Gianlu1107/nuvolaMadisoftAPI` — **confermato**: il repo documenta "Nuvola (Madisoft S.p.A.)"; `fonte: supporto.madisoft.it` — **confermato**: accesso a `nuvola.madisoft.it`]
- `nuvolasissiweb.it` **non risolve** (DNS NXDOMAIN, verificato con `getent`, 2026-12-31). Il portale è servito da `https://nuvola.madisoft.it` e da domini per-tenant `https://{tenant}.nuvola.madisoft.it`. [`fonte: verifica DNS locale + magior/nuvola-api TenantApiAdapter` — **confermato** per la non-risoluzione del dominio e il template tenant; **inferito** che gli istituti ex-SissiWeb usino un tenant `*.nuvola.madisoft.it` o direttamente il dominio principale]
- `family.sissiweb.it` è il **vecchio** portale SissiWeb pre-Nuvola (codice utente numerico + password, altro prodotto): NON è il target di questo documento. [`fonte: web search result family.sissiweb.it` — **confermato** come prodotto distinto]

## Transport

- Base URL area studente/tutore: `https://nuvola.madisoft.it/api-studente/v1` [`fonte: Gianlu1107/nuvolaMadisoftAPI docs/API_REFERENCE.md §1.1` — **confermato**]
- Variante per-tenant: `https://{tenant}.nuvola.madisoft.it/api-studente/v1` (stessa superficie, adapter `TenantApiAdapter` — oggi senza auth implementata). [`fonte: magior/nuvola-api tenant_api/adapter.py` — **inferito** (template del wrapper, endpoints non ancora verificati su tenant)]
- Protocollo: REST, `GET`/`POST`, JSON. Nessuna cifratura applicativa (a differenza di Axios: payload in chiaro). [`fonte: tutti i wrapper citati` — **confermato**]
- Auth per tutte le chiamate dati: `Authorization: Bearer <JWT>` + `Accept: application/json` + `User-Agent: okhttp/4.9.2` (UA del client mobile ufficiale Android, usato anche per compatibilità CDN/CloudFront). [`fonte: Gianlu1107 docs §1.1` — **confermato**]

## Envelope di risposta

```json
{
  "listeValori": null,
  "opzioni": [],
  "valori": [ ... ],
  "paginatore": null
}
```

- `valori`: payload principale. `opzioni`: vincoli configurati dalla scuola (es. media ponderata abilitata, giustificazioni). `listeValori`: tabelle di decodifica (es. `idClasse -> nomeClasse`). `paginatore`: metadati paginazione. [`fonte: Gianlu1107 docs §1.2` — **confermato**]
- Convenzioni: date nel **path** in `DD-MM-YYYY`; date/timestamp nel **JSON** in ISO 8601 con offset (`2026-10-15T00:00:00+02:00`); orari `HH:MM`; quasi tutte le richieste studente portano `?contextAlunno={alunnoId}`. [`fonte: Gianlu1107 docs §1.3` — **confermato**]

## Login

Due percorsi noti.

### A. Client nativo/mobile — `POST /api-studente/v1/login` (canale REST)

```json
{
  "username": "mario.rossi",
  "password": "PasswordFittizia123!"
}
```

Risposta 200:

```json
{
  "token": "eyJhbG...RING",
  "refreshToken": "7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6b",
  "id": "f1a2b3c4-d5e6-47a8-9b0c-1d2e3f4a5b6c",
  "idAnagrafica": 1042,
  "nome": "MARIO",
  "cognome": "ROSSI",
  "aree": [{"ruolo": "tutore", "nome": "Area tutore", "link": "https://nuvola.madisoft.it/area-tutore"}],
  "codiceCliente": "RMIC8AB001",
  "username": "mario.rossi",
  "dataScadenzaCredenziali": "2027-06-30T23:59:59+02:00",
  "richiesto2FA": false
}
```

[`fonte: Gianlu1107 docs §2.1` — **inferito**: documentato dal wrapper come contratto del client nativo; non verificato live da noi]

Rinnovo token: `POST /api-studente/v1/refresh-token` con body `{"refresh_token": "..."}` — **attenzione: chiave `refresh_token` snake_case in richiesta, `refreshToken` camelCase in risposta di login**. [`fonte: Gianlu1107 docs §2.2` — **inferito**]

### B. Flusso web (attuale, Keycloak OIDC — stato 2026-09)

1. `GET https://nuvola.madisoft.it/connect/authentication-service` → 302 verso `https://auth.nuvola.madisoft.it/realms/nuvola/protocol/openid-connect/auth` con `client_id=web`, `redirect_uri=/connect/authentication-service/check`.
2. La pagina login è una SPA React (Keycloak, tema `nuvola-theme`); il form va costruito leggendo `kcContext.url.loginAction` dallo `<script>` inline (contiene già `session_code` ed `execution`).
3. `POST` su quel `loginAction` con campi `username`, `password`, `credentialId`.
4. Redirect a `/connect/authentication-service/check?code=...&state=...` → setta il **cookie di sessione `nuvola`**.
5. `GET /api-studente/v1/login-from-web` con il cookie `nuvola` → restituisce `token` (JWT), `refreshToken`, `aree`, `richiesto2FA` e altri campi.
6. Da lì in poi: Bearer token su tutti gli endpoint `api-studente/v1/...`.

Tutti redirect HTTP tranne il POST al punto 3. Il direct grant Keycloak (`POST /protocol/openid-connect/token` con `grant_type=password`) risponde `401 unauthorized_client` — non utilizzabile. Il vecchio flusso Symfony (`GET /` + form `_csrf_token` + `POST /login_check`) **non esiste più**. [`fonte: magior/nuvola-api docs/nuvola-devtools-findings.md + legacy_student_api/adapter.py` — **confermato**: implementato e usato dal wrapper]

Metodo di login raccomandato per il wrapper: **A** per l'app mobile (un POST, token diretto); **B** se si replichi il flusso web.

## Servizi dati (area studente)

Tutti `GET` su `https://nuvola.madisoft.it/api-studente/v1` con `Authorization: Bearer <JWT>`; `?contextAlunno={id}` su tutte le risorse studente. ID studente dall'elenco `/alunni`. [`fonte: Gianlu1107 docs + magior adapter + devtools findings` — **confermato** per l'esistenza e il path degli endpoint]

| Servizio | Endpoint | Contenuto | Fonte | Stato |
|---|---|---|---|---|
| Studenti | `GET /alunni` | anagrafica studenti del profilo | Gianlu1107 §3.1, magior adapter, Mitaka `alunni(token)` | confermato |
| Menu sezioni | `GET /alunno/{id}/menu?contextAlunno={id}` | flag di accesso per sezione (es. `voto_accesso_sezione_abilitato`, `compito_accesso_lista`, `argomento_lezione_accesso_lista`) — preflight per evitare 403 | magior devtools findings + adapter | confermato |
| Notifiche | `GET /alunno/{id}/notifiche/conteggio?contextAlunno={id}` | conteggi badge | devtools findings, Gianlu1107 §7.1 | confermato |
| Voti (ultimi) | `GET /alunno/{id}/voti?contextAlunno={id}&limit=10` | ultimi voti | devtools findings, magior adapter, Gianlu1107 §5.4 | confermato |
| Periodi | `GET /alunno/{id}/frazioni-temporali?contextAlunno={id}` | frazioni temporali (periodi) | devtools findings, magior adapter, Gianlu1107 §5.1 | confermato |
| Voti per materia | `GET /alunno/{id}/frazione-temporale/{periodo}/voti/materie?contextAlunno={id}` | materie del periodo | devtools findings, Gianlu1107 §5.2 | confermato |
| Voti materia | `GET /alunno/{id}/frazione-temporale/{periodo}/voti/materia/{materiaId}?contextAlunno={id}` | voti di una materia nel periodo | devtools findings, Gianlu1107 §5.3 | confermato |
| Compiti | `GET /alunno/{id}/compito/elenco/{data}?contextAlunno={id}` | compiti per data (`DD-MM-YYYY`) | devtools findings, magior adapter, Gianlu1107 §4.1 | confermato |
| Argomenti lezioni | `GET /alunno/{id}/argomento-lezione/elenco/{data}?contextAlunno={id}` | argomenti per data | devtools findings, magior adapter, Gianlu1107 §4.2 | confermato |
| Orario/eventi classe | `GET /alunno/{id}/eventi-classe?...` | orario/eventi della classe | devtools findings, Gianlu1107 §4.3 | confermato |
| Orario materia | `GET /alunno/{id}/eventi-classe-materia?...` | eventi per materia | devtools findings, Gianlu1107 §4.4 | confermato |
| Eventi studente | `GET /alunno/{id}/eventi-alunno?...` | eventi individuali (assenze a lezione ecc.) | devtools findings, Gianlu1107 §4.5 | confermato |
| Assenze | `GET /alunno/{id}/assenze?...` | assenze/ritardi/uscite | devtools findings, magior adapter, Gianlu1107 §6.1 | confermato |
| Note | `GET /alunno/{id}/note?...` | note disciplinari | devtools findings, magior adapter, Gianlu1107 §6.2 | confermato |
| Pagamenti | `GET /alunno/{id}/pagamenti?...` | pagamenti | devtools findings, Gianlu1107 §7.2 | confermato |
| Comunicazioni | bacheca: `GET /alunno/{id}/bacheca` (e documenti allegati) | circolari/comunicazioni | magior adapter (`list_noticeboards`, `list_noticeboard_documents`) | inferito (nomi operazioni del wrapper; path esatto da verificare) |
| Docenti | nel payload di compiti/voti/argomenti (campo `docente`) | docente per compito/voto | devtools findings (campi confermati) | confermato come campo, **non** come endpoint dedicato |
| Questionari/moduli | operazioni `list_questionnaires`, `list_fillable_forms`, `list_booked_meetings`, `list_teacher_materials` | modulistica/materiali | magior TenantApiAdapter | inferito (stub non implementato) |

## Esempi di campi JSON (dalle fonti)

Compito (dalla UI di Nuvola, campi confermati; valori anonimizzati nella fonte): [`fonte: magior devtools findings`]

```json
{
  "docente": "...",
  "materia": "...",
  "nomeArgomento": "...",
  "idArgomento": "...",
  "dataAssegnazione": "...",
  "dataConsegna": "...",
  "descrizioneCompito": "...",
  "allegati": [...],
  "classe": "...",
  "classeId": "..."
}
```

Voto (home "ultimi voti"): [`fonte: magior devtools findings`]

```json
{
  "nomeMateria": "...",
  "idMateria": "...",
  "idFrazioneTemporale": "...",
  "data": "...",
  "docente": "...",
  "tipologia": "...",
  "valutazione": "...",
  "valutazioneMatematica": "...",
  "faMedia": true,
  "peso": "...",
  "descrizione": "...",
  "obiettivi": []
}
```

Login/response e envelope: vedi sezioni sopra. [`fonte: Gianlu1107 docs §2.1` — **inferito**]

## Errori e note operative

- La sezione `menu` dichiara cosa è abilitato per lo studente: interrogarla come preflight evita `403` rumorosi su sezioni disattivate dalla scuola (es. `voto_accesso_sezione_abilitato=false` → i 403 sui voti sono un vincolo reale, non un problema di auth). [`fonte: magior devtools findings` — **confermato**]
- Date malformate nel path (`!= DD-MM-YYYY`) generano `404`/`500`. [`fonte: Gianlu1107 docs §1.3` — **inferito**]
- Token scaduto → 401; rinnovare via `/refresh-token` (flusso A) o rifare login-from-web (flusso B). [`fonte: Gianlu1107 §2.2 + magior adapter` — **inferito**]

## Note di implementazione

Client Dart proposto: `lib/core/data/remote/api/nuvola_client.dart` (HTTP puro, nessuna crypto necessaria — il contratto è REST JSON in chiaro). Preflight su `/menu` per le sezioni disabilitate.

## Crediti

Contratto ricostruito dal lavoro pubblico della community:

- https://github.com/Gianlu1107/nuvolaMadisoftAPI — documentazione tecnica analitica dell'API REST Nuvola (Python)
- https://github.com/magior/nuvola-api — wrapper Python, due backend (legacy student API con flusso Keycloak completo + tenant API); `docs/nuvola-devtools-findings.md` = osservazioni DevTools sui flussi reali di `nuvola.madisoft.it` (aggiornato 2026-09-17)
- https://github.com/Mitaka-Bot/NuvolaRegistroElettronico — client Python (csrf → login → bearer → alunni/voti/compiti)
- https://github.com/dddevid/Volta — client Flutter per Nuvola (Madisoft) e Argo didUP
- https://supporto.madisoft.it — KB ufficiale primo accesso / accesso a `nuvola.madisoft.it`

Contratto API: fatti/interoperabilità. Il codice di questo client va scritto da zero per questo progetto.
