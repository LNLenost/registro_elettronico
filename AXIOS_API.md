# Axios Cloud API — reverse engineering notes

Registro elettronico Axios Italia (axiositalia.com), app studenti `com.axiositalia.re.students`.

Protocollo verificato live a mano (solo analisi statica dell'app ufficiale + osservazione risposta server, niente credenziali personali, niente bypass TLS). Fonti pubbliche usate come riferimento del contratto: gist `lu2000luk` "Axios API" e wrapper `Invy55/AxiosStAPI` — crediti in fondo.

## Transport

- Endpoint studenti: `https://wsalu.axioscloud.it/webservice/AxiosCloud_Ws_Rest.svc`
- Metodo: `GET` con un solo query param: `?json=<payload cifrato>`
- Headers dell'app ufficiale: `X-Requested-With: com.axiositalia.re.students`, `Content-Type: text/plain; charset=utf-8`, UA WebView Android.

## Cifratura (obfuscation layer)

Ogni payload e risposta:

1. JSON stringify
2. RC4 con chiave `Cf4G8nepTqwyp2Y4suvQMdQJ` (chiave vecchia: `ppepsflssc05102017`)
3. Base64
4. URL-encode: **singolo** per tutti i servizi, **doppio solo per `Login2`** (verificato live: singolo su Login2 → "Parametri non corretti")

Risposta: `"ciphertext"` tra virgolette, con `/` escaped come `\/`. Decodifica inversa: strip quotes → URL-decode (loop fino a stabilità) → Base64 decode → RC4 → JSON (latin1).

## Login

`GET .../Login2?json=...`

```json
{
  "sCodiceFiscale": "<codice fiscale della SCUOLA>",
  "sUserName": "<username, solitamente numerico>",
  "sPassword": "<password>",
  "sAppName": "ALU_APP",
  "sVendorToken": "5ed95c58-fbc2-4db8-92cb-7e1e73ba2065"
}
```

La risposta contiene `response.usersession` (GUID) necessario per tutte le altre chiamate.

## Data retrieval

`GET .../RetrieveDataInformation?json=...`

```json
{
  "sCodiceFiscale": "<scuola>",
  "sSessionGuid": "<usersession dal login>",
  "sCommandJSON": {"sApplication": "FAM", "sService": "<service>", "data": {...}},
  "sVendorToken": "5ed95c58-fbc2-4db8-92cb-7e1e73ba2065"
}
```

`sCommandJSON` va inviato come **oggetto JSON annidato**, non come stringa.

Servizi noti (`data` tipicamente `{"alunnoId": "<id>"}; per TIMELINE: {"dataGiorno": "gg/mm/aaaa"}`):

| Service | Contenuto |
|---|---|
| `GET_TIMELINE` | eventi giornalieri + totals assenze + media |
| `GET_STUDENTI` | anagrafica studente (`data: {appName: ALU_APP}`) |
| `GET_COMUNICAZIONI` | comunicazioni |
| `GET_COMPITI_MASTER` | compiti |
| `GET_ORARIO_MASTER` | orario |
| `GET_MATERIALE_MASTER` | materiale didattico |
| `GET_ARGOMENTI_MASTER` | argomenti lezioni |
| `GET_VOTI_LIST_DETAIL` | voti |
| `GET_ASSENZE_MASTER` | assenze |
| `GET_NOTE_MASTER` | note disciplinari |
| `GET_AUTORIZZAZIONI_MASTER` | autorizzazioni |
| `GET_PAGELLA_MASTER` | pagella |
| `GET_CURRICULUM_MASTER` | curriculum |
| `GET_PAGOSCUOLA_MASTER` | pagamenti |
| `GET_DOCUMENTI_MASTER` | documenti |

Senza sessione: `RetrieveAPPCustomerInformationByString` con `{"sSearch": "<cap/città/nome>", "sVendorToken": "..."}` cerca le scuole (verificato live: restituisce istituti reali con `fsCF`, `fsCitta`, ecc.).

## Note di implementazione

Client Dart: `lib/core/data/remote/api/axios_client.dart` (crypto RC4 pura Dart, nessuna nuova dipendenza). Test con vector generato da implementazione verificata live: `test/axios_client_test.dart`.

## Crediti

Contratto ricostruito grazie al lavoro pubblico della community:

- https://gist.github.com/lu2000luk/c6b389ae0af5c5f7b64c8977dddce966 (decompilazione app Axios, TypeScript)
- https://github.com/itasimo/RegistroElettronicoAxiosAPI (documentazione, JS)
- https://github.com/Invy55/AxiosStAPI (Python, header/chiavi app ufficiale)

Contratto API: fatti/interoperabilità. Il codice di questo client è scritto da zero per questo progetto.
