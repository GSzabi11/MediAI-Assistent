# MediAI — backend (Spring Boot)

REST API, adatbázis-séma, szabálymotorok és az AI-feladatok ütemezése. A Python-szolgáltatásokat REST-en hívja,
azok callbackkel válaszolnak; **a backend sosem hívja közvetlenül az Ollamát.**

| | |
|---|---|
| Nyelv / keretrendszer | Java 25, Spring Boot 4.1.x (`spring-boot-starter-webmvc`, `data-jpa`, `flyway`, `validation`, `actuator`) |
| Adatbázis | PostgreSQL 17 + pgvector (`hibernate-vector`), séma: Flyway `V1`–`V35` |
| Egyéb függőségek | `spring-security-crypto` (BCrypt jelszó-hash), `jsoup` (szerkesztett HTML szűrése), `jackcess` (NEAK PUPHA `.mdb` olvasása) |
| Port | 8080 |

## Futtatás (Windows)

```powershell
# a repó gyökerében: Postgres (pgvector, host-port 5433)
docker compose up -d db

cd backend
.\mvnw.cmd spring-boot:run          # http://localhost:8080
.\mvnw.cmd -DskipTests package      # futtatható jar: target\mediai-0.0.1-SNAPSHOT.jar
.\mvnw.cmd test                     # tesztek (a contextLoads-hoz futó DB kell)
```

Induláskor a Flyway lefuttatja az új migrációkat, majd a Hibernate **csak ellenőriz** (`ddl-auto=validate`).
A `MEDIAI_AI_TOKEN` nélkül az alkalmazás nem indul (fail-closed).

Dockerben: `backend/Dockerfile` (két lépcsős build, `eclipse-temurin:25`), a teljes rendszerrel együtt
indul — ld. a gyökér [README](../README.md) „Teljes rendszer Dockerben” részét.

## Konfiguráció

A beállítások a `src/main/resources/application.properties`-ben vannak; a titkok és a gépfüggő értékek a repó
gyökerében lévő `.env`-ből jönnek (`spring.config.import=optional:file:../.env[.properties]`).

| Kulcs / változó | Alap | |
|---|---|---|
| `POSTGRES_PORT`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | `5433`, `mydatabase`, `postgres`, `password` | adatbázis |
| `MEDIAI_AI_TOKEN` | — (kötelező) | közös titok a Pythonnal (`X-Internal-Token`, mindkét irányban) |
| `MEDIAI_AI_SERVICE_URL` | `http://localhost:8001` | docproc |
| `MEDIAI_VOICE_SERVICE_URL` | `http://localhost:8002` | hangszolgáltatás |
| `MEDIAI_CALLBACK_BASE_URL` | `http://localhost:8080` | erre hív vissza a Python |
| `ASR_MODEL` | `large-v3` | a felvétel `asr_model` alapértéke |
| `mediai.storage.documents-dir` | `data/documents` | leletek és hangfelvételek (`{betegId}/…`) |
| `mediai.storage.voice-dir` | `data/voice` | hangprofil-minták |
| `MEDIAI_DRUGS_REFRESH_CRON` | `0 30 3 3 * *` | gyógyszer-referencia frissítése (hónap 3-án 3:30; `-` = ki) |
| `MEDIAI_DRUGS_IMPORT_ON_STARTUP` | `true` | üres referenciaadatnál induláskor letölt |
| `MEDIAI_DRUGS_RXNORM_ENABLED` | `true` | ATC-kód → RxNorm lekérdezés (csak kód megy ki) |

A feltöltés-korlát 20 MB (`spring.servlet.multipart.*`). A `data/` gitignore-olva van: **betegadat sosem kerül
a gitbe.**

## Csomagszerkezet

Funkció szerinti csomagolás, modulon belül rétegek: `api/` (controller, request/response record DTO-k),
`persistence/` (entitás, repository), `service/`, `exception/`. Modulokon átnyúló dolog a `common/`-ban.

| Csomag | Feladat | Végpont |
|---|---|---|
| `common` | `GlobalExceptionHandler` (ProblemDetail), `ReadOnlyModeInterceptor`, aszinkron / web-konfig, `AudioStorage` | — |
| `user` | felhasználó (`DOCTOR` / `ADMIN`), belépés (BCrypt) | `/api/users`, `/api/auth` |
| `patient` | beteg, keresés (POST, a TAJ nem mehet query stringbe) | `/api/patients` |
| `medicalcare` | ellátás (SBO / ambuláns / echo), nyitás, zárás | `/api/medical-cares` |
| `document` | PDF / kép / szöveg feltöltés, SHA-256, kinyert szöveg, RAG-darabok | `/api/documents`, `…/{id}/chunks` |
| `processing` | AI-feladatok átadása a Pythonnak + callbackek, elakadt feladatok folytatása | `/api/documents/{id}/processing-result`, `/api/recordings/{id}/processing-result` |
| `lab` | laboreredmények, idősor, egységes vizsgálatnév (`LabTestNames`) | `/api/lab-results` |
| `medication`, `allergy` | gyógyszer- és allergialista | `/api/medications`, `/api/allergies` |
| `statement` | állítások (szabály / forrás / modell) és jóváhagyásuk | `/api/statements`, `…/{id}/approvals` |
| `rule` | determinisztikus szabályok: `LabReferenceRangeRule`, `DrugInteractionRule` + induláskori backfill | — |
| `drug` | gyógyszer-referencia (PUPHA, DDInter, RxNorm) letöltése, importja, ad hoc ellenőrzés | `/api/drug-reference/…`, `/api/patients/{id}/drug-interactions/…` |
| `summary` | Klinikai státusz összefoglaló | `/api/clinical-summaries` |
| `chat` | Klinikai asszisztens (memóriában, `ChatMessageStore`, 2 óra) | `/api/chat-messages` |
| `medicalhistory` | kórtörténet, dokumentum-kivonatok, DOCX-export | `/api/medical-histories` |
| `epicrisis` | epikrízis ellátásonként, DOCX | `/api/epicrises` |
| `research` | szakirodalmi kutatás, `OutboundQueryGate` (betegazonosító-szűrő a kimenő kérésre) | `/api/research`, `/api/research-contexts` |
| `voiceprofile` | hangprofil (biometrikus; a hanglenyomat nem kerül a válaszba) | `/api/voice-profiles` |
| `recording`, `utterance` | felvétel (állapotgép), megváltoztathatatlan megszólalások | `/api/recordings`, `…/{id}/utterances` |
| `keyword`, `recordingsummary`, `recordingfinding` | a felvétel kulcsszavai, összefoglalója, 6 csoportja | `/api/recordings/{id}/…` |
| `audit` | hozzáférési napló (`AccessLogInterceptor` minden `/api/**` hívásra) | `/api/access-logs` |

A végpontok áttekintő térképe: `MediAI API-térkép.html` (a repó gyökerében).

## Fő folyamatok

**PDF-feltöltés** — `POST /api/documents` (multipart) → a backend tárolja (`{betegId}/PROCESSING/{sha256}.pdf`),
202 → commit után `ProcessingDispatcher` átadja a docprocnak → a Python `POST /api/documents/{id}/processing-result`
callbackkel visszaírja a típust, dátumot, szöveget, laborsorokat, gyógyszert, allergiát, állításokat és RAG-darabokat,
egy tranzakcióban → a labormentés eseményére lefut a referencia-szabály. Részletek:
[docs/document-processing.md](../docs/document-processing.md).

**Hangfelvétel** — `POST /api/recordings` (multipart, hang) → `PROCESSING` → `RecordingDispatcher` → hangszolgáltatás
→ callback (megszólalások + kulcsszavak) → csoport-kinyerés → összefoglaló. Részletek:
[docs/voice-module.md](../docs/voice-module.md).

**Elakadt feladatok** — a Python sora csak memóriában él. Ütemezett őrök (percenként): `DocumentProcessingResume`
(a `PROCESSING` PDF-et újra átadja), `VoiceLostJobs` (a felvételt újra átadja, a többi hangfeladatot `FAILED`-re
állítja), `ResearchLostJobs`.

**Szabálymotorok** — `LabReferenceRangeRule` és `DrugInteractionRule`: `DETERMINISTIC_RULE` állítást írnak,
idempotensen; induláskor egyszer minden betegre lefutnak (`RuleBackfill`, `DrugInteractionBackfill`).

**Csak-olvasó mód** — `X-Access-Mode: READ_ONLY` fejlécnél a `ReadOnlyModeInterceptor` az engedélylistán kívüli
író hívást 403-mal tiltja. Részletek: [docs/care-context.md](../docs/care-context.md).

## Szabályok fejlesztéshez

- **Alkalmazott migrációt soha ne szerkessz** (Flyway checksum). Új változás = új `Vn__leiras.sql`
  (`src/main/resources/db/migration`). Fejlesztői DB elakadásnál a teljes reset `docker compose down -v` — ez
  **minden adatot töröl**, előtte `tools\db-backup.ps1`.
- Entitás: sima osztály, `protected` no-arg konstruktor; DTO: `record`; controller entitást sosem ad vissza.
- Érzékeny keresés (TAJ, név): POST + body, sosem query string.
- Minden időbélyeg `TIMESTAMPTZ`; TAJ `VARCHAR(9)`.
- Az adatmodell döntései: [docs/schema-decisions.md](../docs/schema-decisions.md).

## Tesztek

Kevés automatikus teszt van (`src/test/java`): `ReadOnlyModeInterceptorTest`, `DrugRoutesTest`,
`DocumentProcessingResumeTest`, `VoiceLostJobsTest`, `ResearchLostJobsTest`, `OutboundQueryGateEvalTest`
(a kimenő kapu tesztvektorai) és a `MediaiApplicationTests` (contextLoads, futó DB-vel).

```powershell
.\mvnw.cmd -q test -Dtest=OutboundQueryGateEvalTest
```

## Ismert korlátok

- Nincs valódi hitelesítés: a felhasználó az `X-User-Id` fejlécből jön, ezt bárki beírhatja.
- A beteg törlésekor a fájlok (`data/documents/{betegId}/`) a lemezen maradnak.
