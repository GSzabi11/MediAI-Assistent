# ai-service — Python AI-szolgáltatások

Két önálló FastAPI-szolgáltatás és egy mérőkörnyezet. Mindkét szolgáltatás a Springtől kap feladatot (REST, 202),
saját soros sorban dolgozza fel, és callbackkel válaszol; a modelleket csak helyben futtatja (Ollama, helyi
Whisper / pyannote). A közös beállítás a repó gyökerében lévő `.env` (sablon: `.env.example`).

| Mappa | Port | Feladat | Venv | README |
|---|---|---|---|---|
| `docproc/` | 8001 | PDF-feldolgozás, RAG-embedding, Klinikai státusz, chat, kórtörténet, epikrízis, szakirodalom | `docproc\.venv` (torch nélkül) | [docproc/README.md](docproc/README.md) |
| `voice/` | 8002 | hangprofil, átirat, diarizáció, átnézés, kulcsszó, összefoglaló, csoportok + CLI-prototípus | `voice\ai_env` (CUDA-s torch) | [voice/README.md](voice/README.md) |
| `eval/` | — | megismételhető mérések szintetikus adaton | a fenti venv-ek | [eval/README.md](eval/README.md) |
| `gpulock.py` | — | folyamatközi fájlzár: egyszerre egy GPU-feladat a gépen (8 GB VRAM) | — | — |
| `models/` | — | Whisper, pyannote, wespeaker (`voice\download_models.py` tölti; gitignore) | — | — |

## Közös szabályok

- **Token**: minden kérés `X-Internal-Token: <MEDIAI_AI_TOKEN>`; beállítás nélkül egyik szolgáltatás sem indul.
- **Offline**: futás közben semmi nem töltődik le. Az egyetlen kifelé hívó kód a `docproc/literature.py`
  (PubMed, Europe PMC, iCite), és csak a Spring által szűrt keresőkifejezést küldi.
- **Fájlhozzáférés**: a Spring a fájl abszolút útját küldi; ha a `MEDIAI_DOCUMENTS_ROOT` / `MEDIAI_VOICE_ROOT` be van
  állítva, csak ezek alól olvasnak.
- **Modell-kimenet sosem megy ellenőrzés nélkül tovább**: idézet-visszakeresés, szám- és forrás-ellenőrzés kódban;
  a producer-mezőbe modellnév + seed + prompt-hash kerül.
- **Sorok csak memóriában**: leállás után a Spring az elveszett feladatokat a `/health` alapján felismeri, és újra
  átadja (PDF, felvétel) vagy `FAILED`-re állítja (újrakérhető).

## Indítás röviden (Windows, két terminál)

```powershell
cd ai-service\docproc; .venv\Scripts\activate; python app.py       # :8001
cd ai-service\voice;   ai_env\Scripts\activate; python service.py  # :8002
```

Előtte fusson az Ollama a szükséges modellekkel (ld. a gyökér [README](../README.md)). Dockerben mindkettő a
`compose.full.yaml`-ból indul (`docproc/Dockerfile`, `voice/Dockerfile`, build-kontextus: `ai-service/`).
