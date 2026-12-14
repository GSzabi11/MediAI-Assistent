# MediAI Assistant — frontend

React 19 + TypeScript + Vite, react-router. Nincs UI-könyvtár: a vizuális
identitás a `src/styles/tokens.css` tokenjeiből jön.

## Indítás (Windows)

A frontend a Spring Boot backendre épül — demó adat nincs, előbb a backend
(és a Postgres) fusson (ld. a gyökér [README](../README.md)).

```powershell
cd frontend
npm install        # első alkalommal (Node.js 20+)
npm run dev        # http://localhost:5173
npm run build      # típusellenőrzés + éles build → dist\
npm run lint       # oxlint
```

Dev módban a `/api` kéréseket a Vite a `localhost:8080`-ra proxyzza (CORS
nélkül). Másik backend-példányhoz (pl. teszt-adatbázissal):
`$env:MEDIAI_PROXY_TARGET="http://localhost:8081"; npm run dev`. A Vite a repó
gyökerében lévő `.env`-et olvassa (`envDir: '..'`); a böngészőbe csak a `VITE_`
előtagú változó kerül (`VITE_API_BASE`, alap `/api`).

**Dockerben** (`compose.full.yaml`): a `Dockerfile` Vite-buildet készít, és
nginx szolgálja ki a :80-on (a hoston :5173); az `nginx.conf` a `/api`-t a
`backend:8080`-ra továbbítja (25 MB feltöltés, 600 mp időkorlát), az ismeretlen
utat az `index.html`-re irányítja (SPA).

Betűtípus az npm-ből (`@fontsource/atkinson-hyperlegible-*`), PDF-megjelenítés
`pdfjs-dist`-tel — futás közben nincs külső letöltés (Google Fonts sem).

**Belépés (`/`, a kezdőoldal):** a többi oldal belépést kér. Itt lehet belépni
(`POST /api/auth/login`) vagy új orvos/admin profilt létrehozni
(`POST /api/users`, utána automatikus belépés). A belépett felhasználó
azonosítója megy minden kérés `X-User-Id` fejlécében (hozzáférési napló), és
ő a jóváhagyások, ellátások, felvételek `userId`-ja. Induláskor a tárolt
belépést a backend ellenőrzi (`GET /api/users/{id}`): adatbázis-visszaállítás
után a nem létező vagy más felhasználóra mutató belépés kiléptet.

> **Még nem valódi védelem:** a backend nem ad munkamenetet/tokent, a
> végpontjai továbbra is elhiszik az `X-User-Id` fejlécet. A belépés és az
> admin-oldal jogosultsága a felületet zárja le, nem az API-t. A valódi
> megoldás a Spring Security.

## Oldalak

| Útvonal | Tartalom |
|---|---|
| `/` | belépés + új profil (orvos / admin) |
| `/patients` | beteglista, keresés (TAJ vagy név + anyja neve + szül. dátum), új beteg |
| `/betegek/:id` | betegoldal — fülek: Klinikai státusz (alapértelmezett), Medical history, Labor-idősor, Átirat, Ellátások, Gyógyszer és allergia, Szakirodalom; a dokumentumok a bal oldali (összecsukható) forráslistából nyílnak; jobbra az Állítások és a Klinikai asszisztens (chat) összecsukható paneljei. Betegválasztás után ellátás nyitása vagy csak-olvasó Informálódás mód (`EllatasKontextus.tsx`, [docs/care-context.md](../docs/care-context.md)) |
| `/profil` | saját adatok, hangprofil (aktív, előzmény, új), saját hozzáférési napló |
| `/admin` | csak adminnak: felhasználók szerepkör szerint, keresés névre/emailre, kiválasztott felhasználó hangprofilja és naplója |

## Szerkezet

```
src/
  api/
    dto.ts         a backend DTO-k PONTOS tükre (…/api/*Request.java, *Response.java)
    types.ts       nézet-típusok — ezt látják a komponensek
    mappers.ts     DTO ↔ nézet leképezés (egyetlen helyen)
    importok.ts    gépi formátumok ellenőrzése (Python átirat, RAG-darabok)
    index.ts       az api-kliens: minden backend-hívás
    http.ts        fetch-wrapper: X-User-Id fejléc, ProblemDetail-hibák, multipart, blob
    currentUser.ts a belépett felhasználó (id, név, szerepkör)
  patient/
    PatientContext.tsx   az aktív beteg egyetlen igazságforrása + csendes frissítés
    EllatasKontextus.tsx aktív ellátás VAGY csak-olvasó Informálódás mód (X-Access-Mode fejléc)
  components/
    allitas/       kártya, lista, jóváhagyás (+ előzmény, új döntés), idézet
    DokumentumFul / DocumentViewer / DokumentumReszek   feltöltés, szöveg, kijelölés → idézet, RAG
    AtiratFul / TranscriptView   új felvétel, állapotgép, átirat-import, idézet a megszólalásból
    LabTrend.tsx         diagram + táblázat, szűrés, mérés részletei, panel rögzítése
    EllatasPanel / EllatasValaszto / GyogyszerAllergiaPanel / HangprofilPanel / NaploTabla
    KlinikaiStatusz.tsx  AI-összefoglaló, proaktív javaslatok, fő eltérések
    ChatPanel.tsx        Klinikai asszisztens (RAG-chat, forrás-hivatkozással)
    KortortenetFul / EpikrizisPanel / DokSzerkeszto   kórtörténet, epikrízis, közös szerkesztő + DOCX
    FelvetelElemzes / FelvetelCsoportok   kulcsszavak, összefoglaló, 6 csoport a felvételből
    GyogyszerInterakcio.tsx   interakció-riasztások, ad hoc ellenőrzés
    SzakirodalomFul / KeresoFogalmak   szakirodalmi kutatás, szerkeszthető keresőfogalmak
    PdfNezet.tsx         PDF (pdfjs), a laborsor kiemelése az eredeti leleten
    ErrorBoundary.tsx    renderelési hibánál hibaállapot, nem fehér oldal
  lib/
    useAsync.ts    betöltés (reload) + csendes frissítés (refresh)
    useAkcio.ts    egy művelet (mentés, lezárás) folyamatban/hiba állapota
    kijeles.ts     szövegkijelölés → Unicode code-point tartomány
    format.ts      dátum (helyi idő), szám (magyar), méret
    hangfelvetel.ts      MediaRecorder (WebM/Opus, 32 kbit/s) — hangprofil és felvétel
    atiratKiemeles.tsx   kulcsszó-kiemelés (ugyanaz a szótő-szabály, mint a voice/keywords.py)
    tema.ts              téma: Rendszer / Világos / Sötét (tokens.css)
  pages/
    AuthPage, PatientListPage, PatientPage, ProfilePage, AdminPage
```

## API-kliens

Minden backend-hívás az `src/api/index.ts`-ben van (a `dto.ts` a backend
`*Request`/`*Response` recordjainak pontos tükre, a `mappers.ts` az egyetlen
DTO ↔ nézet leképezés). A végpontok áttekintése: `MediAI API-térkép.html`
a repó gyökerében és a [backend README](../backend/README.md). A hosszú AI-feladatok
(PDF-feldolgozás, összefoglaló, kórtörténet, epikrízis, felvétel, kutatás) 202-t
adnak, a felület állapot-lekérdezéssel (polling) frissít.

**Gépi formátumok** (a felületről importálhatók, a kliens előbb ellenőrzi):
átirat — a Python `beszed_pipeline.py` kimenete (`chat`: `orvos/beteg/egyéb`
→ `DOCTOR/PATIENT/OTHER`, másodperc → ms) vagy a backend `utterances` tömbje;
RAG-darabok — `{ embeddingModel, chunks: [{ charStart, charEnd, embedding[1024] }] }`.
Állítás csak kézzel, kijelölt idézetként hozható létre a felületről (`RETRIEVED_FACT`).

## Biztonsági invariánsok a kódban

- **Beteg-azonosítás:** a `PatientPage` minden betegfüggő adatot egy
  lépésben tölt be, és ha bármelyik elem `patientId`-ja eltér, a nézet nem
  jelenik meg. Minden panel (dokumentum, átirat, labor, ellátás, gyógyszer,
  allergia, napló, részlet-dobozok) külön is összeveti a saját `patientId`-ját
  az aktív beteggel, és eltérésnél elrejti a tartalmat. URL-ből csak az aktív
  beteg dokumentuma/felvétele nyitható. Betegváltáskor a route `key`-je miatt
  minden állapot törlődik.
- **Állítástípusok:** ikon + felirat + szegélystílus, nem csak szín.
  `szabaly`-n nincs döntés-sáv; `modell`-en a bizonytalanság és a jóváhagyás
  kötelező; `forras` megerősíthető — gyógyszer/allergia forrása csak
  jóváhagyott állítás lehet. Döntés után az érvényes állapotot a backend adja
  (`GET /statements/{id}`), a kliens nem számolja.
- **Kritikus állítás** nem csukható össze, és szűréskor is látszik.
- **Forrás-hivatkozás:** a dokumentum-tartomány Unicode code pointban értendő
  (mint a backendben) — a kijelölés is így számol, emoji előtte sem csúsztatja
  el; a hangforrás `turnIds`-e a felvétel turn-sorszámai.
- **Nincs csendes kerekítés:** a labor- és dózisbevitel a backend
  tizedes-korlátjához igazodik, cenzorált/kvalitatív érték (`<0,5`,
  `negatív`) nem rögzíthető; a megjelenítés is annyi tizedest mutat, amennyi
  az értékben van.
- **Fájlletöltés** fetch-csel, `X-User-Id` fejléccel — a naplóban látszik, ki
  vitte ki (EXPORT).

## Nyitott kérdések

1. **Chat** — a Klinikai asszisztens működik (`/api/chat-messages`), de a
   beszélgetés nem tárolódik (V25), és chatválaszból nem lesz állítás
   ([docs/clinical-chat.md](../docs/clinical-chat.md)).
2. **Hitelesítés** — a belépés ellenőrzi a jelszót, de a backend nem ad
   munkamenetet: az `X-User-Id` bárki által beírható, és az admin-jogosultságot
   csak a felület tartja be. Admin profilt is bárki létrehozhat.
3. **Képforrás (IMAGE)** — a hivatkozás a dokumentumot nyitja meg, a
   kijelölt terület (bbox) kiemelése még nincs megrajzolva; kézzel képforrású
   idézet nem rögzíthető.
4. **Laborsor → lelet** — a laborsornak nincs karaktertartománya a leleten
   belül, ezért a lelet egésze nyílik meg.
5. **Visszavont forrás** — ha egy gyógyszer/allergia forrás-állítását utóbb
   elutasítják, a tétel a listán marad (a backend nem vonja vissza); a felület
   figyelmeztetést mutat mellette.
