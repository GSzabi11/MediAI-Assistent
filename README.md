# MediAI Assistant

Klinikai döntéstámogató webalkalmazás magyar kórházi / sürgősségi környezetre — BME Mérnökinformatika BSc
szakdolgozat. Az EESZT-szerűen szétszórt betegadatot (PDF-leletek, laboreredmények, gyógyszerek, orvos–beteg
beszélgetés) egy felületen egyesíti, és csökkenti az orvos kognitív terhelését.

> **Csak szintetikus (kitalált) betegadattal használható.** A rendszer nem orvostechnikai eszköz, nem diagnosztizál:
> minden javaslatot az orvos hagy jóvá vagy vet el (human-in-the-loop).

## Mit tud

| Funkció | Röviden | Részletek |
|---|---|---|
| Betegek, ellátások | beteglista, keresés (TAJ / név + anyja neve + szül. dátum), ellátás nyitása / zárása, csak-olvasó „Informálódás” mód | [docs/care-context.md](docs/care-context.md) |
| Dokumentum-feldolgozás | PDF-lelet feltöltése → típus, dátum, laborsorok, gyógyszer, allergia, RAG-darabok automatikusan | [docs/document-processing.md](docs/document-processing.md) |
| Labor-idősor + referencia-szabály | trend-grafikon, tartományon kívüli érték → determinisztikus figyelmeztetés | [docs/schema-decisions.md](docs/schema-decisions.md) (`lab_result`) |
| Gyógyszer-interakció | NEAK PUPHA + DDInter 2.0 helyi táblákból, Java szabálymotor, havi frissítés | [docs/drug-interaction.md](docs/drug-interaction.md) |
| Klinikai státusz | AI-összefoglaló + proaktív javaslatok a leletekből és a felvételekből | [docs/clinical-summary.md](docs/clinical-summary.md) |
| Klinikai asszisztens | RAG-chat a beteg adatain, forrás-hivatkozással (nem tárolódik) | [docs/clinical-chat.md](docs/clinical-chat.md) |
| Hangfelvétel | hangprofil, felvétel → átirat (Whisper + diarizáció), MedGemma-átnézés, kulcsszavak, összefoglaló, 6 szerkeszthető csoport | [docs/voice-module.md](docs/voice-module.md) |
| Kórtörténet (Medical history) | idővonal, diagnózisok, anamnézis, DOCX-export | [docs/medical-history.md](docs/medical-history.md) |
| Epikrízis | ellátásonként, sablon szerint, szerkeszthető, DOCX | [docs/epicrisis.md](docs/epicrisis.md) |
| Szakirodalmi kutatás | PubMed / Europe PMC / iCite, AI-rangsor — az egyetlen funkció, ami a hálózatra megy (csak a keresőkifejezéssel) | [docs/literature-research.md](docs/literature-research.md) |
| Állítások + jóváhagyás | minden orvosnak mutatott állítás típusos (szabály / forrás / modell), forrásra visszakereshető | [docs/schema-decisions.md](docs/schema-decisions.md) (`statement`) |
| Hozzáférési napló | minden `/api/**` hívás naplózva, csak hozzáfűzhető | [docs/schema-decisions.md](docs/schema-decisions.md) (`access_log`) |

## Architektúra

```
 Böngésző (React + Vite, :5173)
      │  /api  (X-User-Id, X-Access-Mode fejléc)
      ▼
 Spring Boot backend (:8080) ──── PostgreSQL 17 + pgvector (Docker, :5433), séma: Flyway V1–V35
      │   ▲                         data/documents/  (leletek, hangfelvételek — gitignore)
      │   │ callback (X-Internal-Token = MEDIAI_AI_TOKEN)
      ▼   │
 ┌────────┴──────────────────────┐      ┌──────────────────────────────┐
 │ docproc (FastAPI, :8001)      │      │ voice (FastAPI, :8002)       │
 │ PDF, összefoglaló, chat,      │      │ hangprofil, Whisper, pyannote│
 │ kórtörténet, epikrízis,       │      │ átnézés, kulcsszó, összefogl.│
 │ szakirodalom                  │      │ csoportok                    │
 └───────────────┬───────────────┘      └───────────────┬──────────────┘
                 │      közös GPU-zár (ai-service/gpulock.py)   │
                 └──────────────► Ollama (:11434) ◄──────────────┘
                                  medgemma, qwen3.5, qwen3-embedding
```

Alapelvek (részletesen: [docs/architecture.md](docs/architecture.md)):

1. **On-premise** — betegadat nem hagyja el a gépet; csak helyi, nyílt súlyú modellek (Ollama). Kivétel: a
   szakirodalmi kutatás keresőkifejezése (a Spring `OutboundQueryGate` szűri) és a gyógyszer-referencia havi
   letöltése (betegadat nélkül).
2. **Human-in-the-loop** — a döntés az orvosé.
3. **Determinisztikus, ahol lehet** — referencia-tartomány, gyógyszer-interakció: Java szabálymotor, nem LLM.
4. **Magyarázhatóság** — minden állítás `statement` sor típussal (`DETERMINISTIC_RULE` / `RETRIEVED_FACT` /
   `MODEL_INFERENCE`), forrással (karakter-offset, PDF-terület, megszólalás `turn_id`), idővel és előállítóval.

Adatfolyam-minta minden AI-funkciónál: a Spring REST-en átadja a feladatot (202), a Python saját sorában
feldolgozza, és callbackkel visszaírja az eredményt. **A Spring sosem hívja közvetlenül az Ollamát.**

## Mappaszerkezet

| Mappa | Tartalom | README |
|---|---|---|
| `backend/` | Spring Boot 4.1, Java 25, Maven — REST API, adatbázis, szabálymotorok | [backend/README.md](backend/README.md) |
| `ai-service/` | Python AI-szolgáltatások (közös GPU-zár) | [ai-service/README.md](ai-service/README.md) |
| `ai-service/docproc/` | dokumentum-feldolgozó + szöveges AI-funkciók (:8001) | [ai-service/docproc/README.md](ai-service/docproc/README.md) |
| `ai-service/voice/` | hangszolgáltatás (:8002) + CLI-prototípus | [ai-service/voice/README.md](ai-service/voice/README.md) |
| `ai-service/eval/` | megismételhető mérések szintetikus adaton | [ai-service/eval/README.md](ai-service/eval/README.md) |
| `frontend/` | React 19 + TypeScript + Vite | [frontend/README.md](frontend/README.md) |
| `tools/` | mérő- és karbantartó szkriptek (mérések, adatbázis-mentés) | [tools/README.md](tools/README.md) |
| `docs/` | architektúra- és funkció-döntések | — |

## Előfeltételek (Windows)

| Komponens | Verzió / megjegyzés |
|---|---|
| JDK | **25** (a Maven wrapper — `mvnw.cmd` — a repóban van, külön Maven nem kell) |
| Docker Desktop | a Postgreshez (`pgvector/pgvector:pg17`, host-port **5433**) |
| Node.js | 20+ (a frontendhez, `npm`) |
| Python | 3.11+; két külön venv: `ai-service/docproc/.venv` és `ai-service/voice/ai_env` |
| CUDA-s PyTorch | a hangmodulhoz; RTX 50xx-hez CUDA 12.8+ (`cu128`) — a fejlesztői gépen torch 2.11 cu128 |
| Ollama | `http://localhost:11434`, a lenti modellekkel |
| GPU | ajánlott NVIDIA, 8 GB VRAM elég (a 27B modell CPU-offloaddal fut, ~3 perc / hívás) |
| Hugging Face token | csak a hangmodellek **egyszeri** letöltéséhez (pyannote feltételek elfogadása) |

### Ollama-modellek

```powershell
ollama pull qwen3-embedding:4b   # KÖTELEZŐ: EMBEDDING_MODEL (1024 dim, RAG)
ollama pull medgemma:27b         # összefoglaló, kórtörténet, epikrízis (SUMMARY_/HISTORY_LLM_MODEL) — pontosabb, lassú
ollama pull medgemma:4b          # dokumentum-kinyerés, hang-átnézés (DOC_LLM_MODEL, LLM_MODEL) — gyors
ollama pull qwen3.5:9b           # szakirodalmi kutatás (RESEARCH_LLM_MODEL), ajánlott chatmodell (CHAT_LLM_MODEL)
```

A modellnevek a `.env`-ben állíthatók; ami üres, az a táblázatban jelzett alapértékre esik vissza
(ld. lent és [`.env.example`](.env.example)).

### Hangmodellek (egyszer, internettel)

```powershell
cd ai-service\voice
ai_env\Scripts\activate
python download_models.py        # faster-whisper large-v3, pyannote, wespeaker → ai-service\models\ (gitignore)
```

Futás közben a rendszer **semmit nem tölt le** (a Hugging Face Hub offline módban, a pyannote telemetria kikapcsolva).

## Konfiguráció — `.env`

Egyetlen `.env` a repó gyökerében, ezt olvassa a Spring, mindkét Python-szolgáltatás, a Docker Compose és a Vite.
Sablon: [`.env.example`](.env.example) → másold `.env` néven, és töltsd ki. Windows-utat perjellel írj
(`C:/Users/...`). A valódi környezeti változó mindig felülírja.

| Változó | Kötelező | Mire |
|---|---|---|
| `MEDIAI_AI_TOKEN` | **igen** | Spring ↔ Python közös titok; nélküle egyik szolgáltatás sem indul. Generálás: `python -c "import secrets; print(secrets.token_urlsafe(32))"` |
| `EMBEDDING_MODEL` | **igen** | pl. `qwen3-embedding:4b`; modellváltás után a régi dokumentumokat újra kell feldolgozni |
| `POSTGRES_USER` / `_PASSWORD` / `_DB` / `_PORT` | — | alap: `postgres` / `password` / `mydatabase` / `5433` |
| `DOC_LLM_MODEL` | — | dokumentum-kinyerés (alap `medgemma:4b`) |
| `SUMMARY_LLM_MODEL` | — | Klinikai státusz; üresen = `DOC_LLM_MODEL`; ajánlott `medgemma:27b` |
| `HISTORY_LLM_MODEL` | — | kórtörténet (és epikrízis); üresen = `SUMMARY_LLM_MODEL` |
| `CHAT_LLM_MODEL` | — | Klinikai asszisztens; üresen = `DOC_LLM_MODEL` |
| `RESEARCH_LLM_MODEL` | — | szakirodalom; alap `qwen3.5:9b` |
| `LLM_MODEL`, `VOICE_REVIEW_MODEL` | — | hangmodul: átnézés, kulcsszó, összefoglaló, csoportok |
| `HF_TOKEN` | csak letöltéshez | pyannote-modellek (`download_models.py`) — NEM azonos a `MEDIAI_AI_TOKEN`-nel |
| `ASR_MODEL` | — | faster-whisper modell, alap `large-v3` |
| `MEDIAI_DOCUMENTS_ROOT`, `MEDIAI_VOICE_ROOT` | — | ha megadod (abszolút út), a Python csak ezek alól olvas |
| `NCBI_API_KEY`, `NCBI_EMAIL` | — | PubMed gyorsabb kvóta |

A teljes lista a szolgáltatások README-jében és a `.env.example`-ben.

## Futtatás

Két indítási mód van — **egyszerre csak az egyik fusson** (ugyanazokat a portokat használják).

### A) Teljes rendszer Dockerben (`docker-up.cmd`)

```powershell
.\docker-up.cmd      # adatbázis-mentés (tools\db-backup.ps1 → db-backups\), majd build + indítás (compose.full.yaml)
.\docker-down.cmd    # leállítás — az adatok megmaradnak
```

- Ugyanaz, kézzel: `docker compose -f compose.yaml -f compose.full.yaml up -d --build`; napló:
  `docker compose -f compose.yaml -f compose.full.yaml logs -f backend`.
- A `compose.full.yaml` a `compose.yaml` kiegészítése: ugyanazt a `db` szolgáltatást és `db_data` kötetet használja,
  adatvesztés nélkül. Négy konténer épül: `backend` (:8080), `docproc`, `voice` (GPU, NVIDIA) és `frontend`
  (nginx, a hoston :5173).
- Az **Ollama a gépen fut** (nem konténerben), a konténerek a `host.docker.internal:11434`-en érik el.
- Kötetként csatolva (nem a képben): `backend\data` (leletek, felvételek, hangprofilok, gyógyszer-referencia) és
  `ai-service\models` (hangmodellek — ezeket előtte egyszer le kell tölteni a `download_models.py`-jal).
- A `.env` itt is kell (`env_file`); a szolgáltatások címeit a compose felülírja.
- **SOHA ne futtasd `docker compose down -v`-vel, és ne nyomj a Docker Desktopban „Reset to factory defaults”-ot**:
  mindkettő törli az adatbázis-kötetet.
- Kézi mentés: `powershell -ExecutionPolicy Bypass -File tools\db-backup.ps1` (a mentések: `db-backups\`).

### B) Kézi indítás (fejlesztéshez, 5 terminál)

Előtte: Docker Desktop és Ollama fusson.

```powershell
# 1. Adatbázis (a repó gyökerében)
docker compose up -d db

# 2. Backend — http://localhost:8080
cd backend
.\mvnw.cmd spring-boot:run

# 3. Dokumentum-feldolgozó — http://127.0.0.1:8001
cd ai-service\docproc
.venv\Scripts\activate
python app.py

# 4. Hangszolgáltatás — http://127.0.0.1:8002
cd ai-service\voice
ai_env\Scripts\activate
python service.py

# 5. Frontend — http://localhost:5173
cd frontend
npm install        # első alkalommal
npm run dev
```

Megnyitás: <http://localhost:5173> → belépés vagy új orvos-profil. Felvételhez előbb a Profil oldalon hangprofilt
kell rögzíteni.

### Portok

| Szolgáltatás | Port |
|---|---|
| Frontend (Vite dev) | 5173 |
| Spring backend | 8080 |
| docproc | 8001 |
| voice | 8002 |
| Ollama | 11434 |
| PostgreSQL (host) | 5433 |

## Adatok és biztonság

- Betegdokumentumok és hangfelvételek: `backend/data/documents/{betegId}/…`; hangprofil-minták:
  `backend/data/voice/`. A `data/`, a `.env`, a venv-ek és a modellek **gitignore-olva** vannak.
- A séma gazdája a Flyway (`backend/src/main/resources/db/migration`). **Alkalmazott migrációt soha ne
  szerkessz** — minden változás új `Vn__leiras.sql`.
- **Ismert korlátok:** nincs valódi hitelesítés (a backend elhiszi az `X-User-Id` fejlécet); a beteg törlésekor
  a fájlok a lemezen maradnak; automatikus tesztek alig vannak.

## Hibaelhárítás

| Tünet | Ok / teendő |
|---|---|
| A Spring vagy a Python nem indul, token-hiba | `MEDIAI_AI_TOKEN` hiányzik a `.env`-ből |
| Flyway checksum-hiba induláskor | alkalmazott migrációt szerkesztettek — állítsd vissza a fájlt |
| A PDF „PROCESSING”-ben marad | fut-e a docproc és az Ollama? Újraindítás után a Spring magától folytatja |
| Felvétel 409 | nincs kész hangprofil (Profil oldal) |
| Port foglalt | a Docker-mód és a kézi indítás egyszerre fut — állítsd le az egyiket |
| `EMBEDDING_MODEL` hiba | `ollama pull qwen3-embedding:4b`, és állítsd be a `.env`-ben |

## Licencek

A DDInter 2.0 adat CC BY-NC-SA (csak nem kereskedelmi használat). A hangmodul licence: `ai-service/voice/LICENSE`.
