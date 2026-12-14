# docproc — dokumentum-feldolgozó szolgáltatás

A Spring backend által beküldött PDF-ek feldolgozása (szöveg, típus, dátum, labor /
ambuláns adatok, RAG-darabok + embedding az Ollamán), sorban, egyszerre egy dokumentum.
Interfész és döntések: [`docs/document-processing.md`](../../docs/document-processing.md).

| Fájl | Feladat |
|---|---|
| `app.py` | FastAPI: `POST /jobs`, `/summaries`, `/medical-histories`, `/epicrises`, `/chats`, `/research-contexts`, `/research-searches`, `/research-evaluations`, `/research-rankings`, `GET /health` |
| `worker.py` | prioritásos sor (a chat elöl) + szekvenciális feldolgozó szál + callback a Springnek |
| `pdf_text.py` | PDF szöveges rétege (PyMuPDF), OCR nincs |
| `classify.py` | LAB / AMBULANCE — kulcsszó-keresés, nem modell |
| `llm.py` | Ollama-hívás, típusfüggő prompt + JSON-séma, prompt-hash |
| `extract.py` | a modell-kimenet determinisztikus visszakeresése, szám/dátum értelmezés |
| `locate.py` | a laborsor helye a PDF-ben (PyMuPDF szó-koordináták → oldal + bbox) |
| `textutil.py` | normalizálás, idézet → code-point offset |
| `chunking.py`, `embedding.py` | RAG-darabolás, embedding Ollamán (`EMBEDDING_MODEL`, 1024 dimre kérve) |
| `summarize.py` | Klinikai státusz összefoglaló ([`docs/clinical-summary.md`](../../docs/clinical-summary.md)) |
| `chat.py` | Klinikai asszisztens (RAG-chat, [`docs/clinical-chat.md`](../../docs/clinical-chat.md)) |
| `literature.py` | PubMed (E-utilities), Europe PMC, iCite — az egyetlen hálózatra hívó modul ([`docs/literature-research.md`](../../docs/literature-research.md)) |
| `research.py` | kutatási betegösszefoglaló + keresőkifejezés, cikkenkénti összefoglaló és relevancia |
| `history.py` | Medical history: dokumentum-kivonatok, idővonal, diagnózisok ([`docs/medical-history.md`](../../docs/medical-history.md)) |
| `epicrisis.py` | Epikrízis ellátásonként ([`docs/epicrisis.md`](../../docs/epicrisis.md)) |

## Telepítés

```powershell
cd ai-service\docproc
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
ollama pull medgemma:4b          # DOC_LLM_MODEL (dokumentum-kinyerés)
ollama pull medgemma:27b         # ajánlott: SUMMARY_LLM_MODEL / HISTORY_LLM_MODEL
ollama pull qwen3.5:9b           # RESEARCH_LLM_MODEL, ajánlott CHAT_LLM_MODEL
ollama pull qwen3-embedding:4b   # EMBEDDING_MODEL (kötelező)
```

Torch nem kell (az embedding is az Ollamán fut), GPU-t csak az Ollama használ.

Modellt a szolgáltatás nem tölt le (Hugging Face-ről sem): az embedding is az Ollamán fut, ha a
`EMBEDDING_MODEL` nincs beállítva, nem indul, ha nincs letöltve, a feldolgozás hibával áll le.

## Indítás

A beállítások a repó gyökerében lévő `.env`-ből jönnek (sablon: `.env.example`, a Spring is
ezt olvassa); a valódi környezeti változó felülírja.

```powershell
cd ai-service\docproc
.venv\Scripts\activate
python app.py                                # http://127.0.0.1:8001
```

Dockerben: `docproc/Dockerfile` (build-kontextus az `ai-service/`, a közös `gpulock.py` miatt), az Ollamát a
`host.docker.internal:11434`-en éri el — ld. a gyökér [README](../../README.md).

Egyszerre egy feladat fut (prioritásos sor, a chat elöl); a GPU-t a hangszolgáltatással közös fájlzár osztja meg
([`../gpulock.py`](../gpulock.py), `MEDIAI_GPU_LOCK`). Minden kérés `X-Internal-Token` fejlécet vár, az eredmény
callbackkel megy vissza a Springnek. A sor csak memóriában él: leállás után a Spring magától újra átadja a
félbemaradt PDF-eket.

| Változó | Alapérték | |
|---|---|---|
| `MEDIAI_AI_TOKEN` | — (kötelező) | közös titok a Springgel; nélküle nem indul |
| `DOCPROC_HOST` / `DOCPROC_PORT` | `127.0.0.1` / `8001` | |
| `MEDIAI_DOCUMENTS_ROOT` | — | ha meg van adva, csak ez alatti fájl olvasható |
| `OLLAMA_URL` | `http://localhost:11434` | |
| `DOC_LLM_MODEL` | `medgemma:4b` | pl. `gemma4:e4b`, `qwen3.5:9b` |
| `SUMMARY_LLM_MODEL` | = `DOC_LLM_MODEL` | Klinikai státusz; ajánlott `medgemma:27b` (8 GB VRAM-on ~3 perc) |
| `HISTORY_LLM_MODEL` | = `SUMMARY_LLM_MODEL` | kórtörténet és epikrízis |
| `CHAT_LLM_MODEL` | = `DOC_LLM_MODEL` | a chat modellje; ajánlott: `qwen3.5:9b` (ld. clinical-chat.md) |
| `RESEARCH_LLM_MODEL` | `qwen3.5:9b` | a szakirodalmi kutatás teljes egészében |
| `NCBI_API_KEY` / `NCBI_EMAIL` | — | opcionális; kulccsal 10 kérés/s a 3 helyett |
| `DOC_LLM_SEED` | `42` | a producer-be is bekerül |
| `DOC_LLM_NUM_CTX` | `16384` | az Ollama alapértéke egy leletet levágna |
| `DOC_LLM_MAX_CHARS` | `40000` | ennél hosszabb szöveg vége nem megy a modellhez |
| `DOC_LLM_TIMEOUT_SEC` | `600` | egy LLM-hívás időkorlátja |
| `DOC_LLM_MAX_OUTPUT_TOKENS` | `4096` | |
| `LITERATURE_TIMEOUT_SEC` | `30` | PubMed / Europe PMC kérés |
| `CHUNK_TARGET_CHARS` / `CHUNK_OVERLAP_CHARS` | `800` / `150` | RAG-darabolás |
| `EMBEDDING_MODEL` | — (kötelező) | Ollama-modellnév, pl. `qwen3-embedding:4b`; 1024 dimre kérjük (pgvector oszlop) |

A prompt vagy az utófeldolgozás érdemi módosításakor emeld a `config.EXTRACTOR_VERSION`-t:
a prompt-hash változik, így a régi és új kinyerések megkülönböztethetők.

## Mérés (fejlesztői gép, RTX 5060 8 GB, `medgemma:latest`, `docproc-5`)

| Lelet | Idő | Eredmény |
|---|---|---|
| EESZT laborlelet, 37 sor | ~90 s | 37/37 sor (1 cenzorált), mind referenciával, 14 kód |
| Synlab laborlelet, 50 sor | ~105 s | 41/41 numerikus sor, 37 kód; 9 kvalitatív kimarad (szabály szerint) |

Előtte a Synlab-lelet hurok miatt 10 perces időtúllépéssel elbukott (ld. docs/document-processing.md).

## Korábbi mérés (`gemma4:e4b`, egyoldalas szintetikus lelet)

Labor: ~60–75 s, 5/5 numerikus sor, a cenzorált/kvalitatív sorok figyelmeztetéssel kimaradtak.
Ambuláns lap: ~65–80 s, 8 állítás, mindegyik idézete visszakeresve. A beágyazott
(nullázható objektumos) séma 4B-s modellel egyetlen elemet adott vissza — ezért lapos a séma,
mintapéldával.
