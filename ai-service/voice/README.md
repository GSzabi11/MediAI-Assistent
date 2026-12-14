# voice — hangszolgáltatás (FastAPI, :8002) és CLI-prototípus

A böngészőben rögzített hangprofilt és orvos–beteg felvételt dolgozza fel: beszédfelismerés (faster-whisper),
beszélő-szétválasztás (pyannote), szerepkiosztás az orvos hanglenyomatához mérve, MedGemma-átnézés, kulcsszavak,
összefoglaló, 6 szerkeszthető csoport. **Futás közben internet nélkül működik.**

Integrációs döntések és mérések: [docs/voice-module.md](../../docs/voice-module.md).

## Folyamat

```
Böngésző (WebM/Opus, 32 kbit/s) ──▶ Spring (data/documents/{beteg}/hangfelvetelek/)
Spring ──{fájl útja, mód, hanglenyomat}──▶ POST /recordings  (202, sorba áll)
  transcription.py  Whisper → pyannote → szerepkiosztás (DOCTOR / PATIENT / OTHER)
  review.py         MedGemma célzott kérdésekkel (bizonytalan szó, beszélő, érték)
  keywords.py       kulcsszó-javaslat, csak ha elhangzott
──callback──▶ Spring: megszólalások + kulcsszavak
Spring ──▶ POST /recording-findings (findings.py) ──callback──▶ csoportok
Spring ──▶ POST /recording-summaries (summary.py) ──callback──▶ összefoglaló
```

Egyszerre egy feladat fut (`worker.py`), a GPU-t a docproc-kal közös fájlzár osztja meg
([`../gpulock.py`](../gpulock.py)). A Whisper és a diarizáció modellje a lépés után felszabadul, hogy a MedGemma
elférjen 8 GB VRAM-ban.

## Végpontok

| Végpont | Feladat |
|---|---|
| `POST /profiles` | hangprofil a 12 felolvasott mondatból + csend-mintából (`enrollment.py`) |
| `POST /recordings` | felvétel átírása, szerepkiosztás, átnézés, kulcsszavak |
| `POST /recording-findings` | csoportok: panasz, diagnózis, beutaló, vizsgálati megállapítás, gyógyszer, javaslat |
| `POST /recording-summaries` | összefoglaló, mondatonként megszólalás-hivatkozással |
| `GET /health` | sor állapota (`pending` lista — a Spring `VoiceLostJobs` ezzel ellenőrzi az elveszett feladatokat) |

Minden kérés `X-Internal-Token: <MEDIAI_AI_TOKEN>` fejlécet vár; az eredmény callbackkel megy vissza a Springnek
(újrapróbálkozással).

## Telepítés (Windows, egyszer)

Python 3.11+ és NVIDIA GPU ajánlott (RTX 50xx-hez CUDA 12.8+).

```powershell
cd ai-service\voice
python -m venv ai_env
ai_env\Scripts\activate
# CUDA-s torch ELŐBB (a fejlesztői gépen 2.11 + cu128)
pip install torch==2.11.0 torchaudio==2.11.0 --index-url https://download.pytorch.org/whl/cu128
pip install -r requirements.txt

# modellek letöltése — az egyetlen lépés, amihez internet és HF_TOKEN kell
python download_models.py                 # ASR_MODEL (.env) + diarizáció + hanglenyomat → ai-service\models\
python download_models.py --asr large-v3-turbo
```

A `HF_TOKEN`-hez a Hugging Face-en el kell fogadni a `pyannote/speaker-diarization-community-1` és a
`pyannote/wespeaker-voxceleb-resnet34-LM` feltételeit. A modellek (~3 GB) az `ai-service/models/` alá kerülnek
(gitignore). Az LLM-hez az Ollamában legyen meg a `LLM_MODEL` / `VOICE_REVIEW_MODEL` (pl. `ollama pull medgemma:4b`).

## Indítás

```powershell
cd ai-service\voice
ai_env\Scripts\activate
python service.py              # http://127.0.0.1:8002
```

Dockerben: `voice/Dockerfile` (python 3.12-slim + torch cu128 + ffmpeg); a modellek kötetként jönnek (`/models`),
a GPU-t a `compose.full.yaml` adja át — ld. a gyökér [README](../../README.md).

## Konfiguráció (`.env`, a repó gyökerében)

| Változó | Alap | |
|---|---|---|
| `MEDIAI_AI_TOKEN` | — (kötelező) | nélküle nem indul |
| `VOICE_HOST` / `VOICE_PORT` | `127.0.0.1` / `8002` | |
| `OLLAMA_URL` | `http://localhost:11434` | alapcím vagy `/api/chat` is lehet |
| `ASR_MODEL` | `large-v3` | faster-whisper modell vagy helyi mappa útja |
| `LLM_MODEL` | `medgemma:4b` | átnézés, kulcsszó, összefoglaló, csoportok |
| `VOICE_REVIEW_MODEL` | = `LLM_MODEL` | ajánlott `medgemma:latest` |
| `VOICE_REVIEW_SEED` | — | |
| `LLM_DEADLINE` | `120` | mp / LLM-hívás |
| `FINDINGS_DEADLINE` | max(`LLM_DEADLINE`, 600) | csoport-kinyerés időkorlátja |
| `MEDIAI_MODELS_DIR` | `ai-service/models` | helyi modellek |
| `VOICE_DIARIZATION_MODEL`, `VOICE_EMBEDDING_MODEL` | a `models/` alatti mappa | felülírható út |
| `MEDIAI_VOICE_ROOT`, `MEDIAI_DOCUMENTS_ROOT` | — | ha megadod, csak ezek alól olvas (abszolút út) |
| `MEDIAI_GPU_LOCK` | `%TEMP%\mediai-gpu.lock` | a docproc-kal közös zárfájl |
| `HF_TOKEN` | — | csak a `download_models.py`-hoz |

## Fájlok

| Fájl | Feladat |
|---|---|
| `service.py` | FastAPI-végpontok, token-ellenőrzés |
| `worker.py` | soros feladatsor + callback |
| `voice_config.py` | beállítások a közös `.env`-ből |
| `enrollment.py`, `profil_core.py` | hangprofil: VAD, minőségellenőrzés, összhang, wespeaker-hanglenyomat |
| `transcription.py` | Whisper, pyannote, szerepkiosztás, megszólalásonkénti hasonlóság |
| `review.py` | MedGemma-átnézés célzott kérdésekkel + determinisztikus őrök |
| `keywords.py` | kulcsszó-javaslat szótő-alapú visszakereséssel |
| `findings.py` | 6 csoport, forrás-ellenőrzés, gyógyszer-javítás |
| `summary.py` | összefoglaló, hivatkozás- és számellenőrzés |
| `local_models.py`, `download_models.py` | helyi modellek, egyszeri letöltés |
| `beszed_pipeline.py`, `hangprofil.py`, `test.py`, `llm_teszt.py` | az eredeti **CLI-prototípus** (fájl / élő mikrofon) és a modell-összehasonlító teszt |

### CLI-prototípus (nem kell a webalkalmazáshoz)

```powershell
python test.py --list-devices                         # mikrofonok
python test.py --mode sbo --doctor-id drkovacs        # élő teszt, profil felvétele ha nincs
python beszed_pipeline.py felvetel.wav --mode sbo --doctor-sample orvos_minta.wav   # fájl alapú, eredmeny.json
python beszed_pipeline.py diktalas.wav --mode echo --no-llm
```

A CLI hangprofiljai az `orvos_profilok/` mappába kerülnek (biometrikus adat, gitignore). A kimenete a frontenden
„kézi” átirat-importként tölthető be.

## Hibaelhárítás

- **„Hiányzik a modell”** — `python download_models.py` (internettel, `HF_TOKEN`-nel).
- **Felvétel 409 a frontenden** — nincs kész hangprofil; a Profil oldalon újra kell venni.
- **CUDA / cuDNN hiba** — a torch nem a CUDA-s változat; telepítsd újra a fenti `--index-url`-lel.
- **Ollama nem érhető el** — a felvétel javítás nélkül elkészül, figyelmeztetéssel.
