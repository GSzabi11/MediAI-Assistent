# tools — karbantartó és mérőszkriptek

## `db-backup.ps1` — adatbázis-mentés

A futó compose `db` konténerből `pg_dump`-pal (egyedi formátum) ment a `db-backups\` mappába
(`mediai_<időpont>.dump`, gitignore — **betegadat!**). A `docker-up.cmd` minden indítás előtt automatikusan lefuttatja.

```powershell
docker compose up -d db
powershell -ExecutionPolicy Bypass -File tools\db-backup.ps1
```

Visszaállítás (üres vagy eldobható adatbázisra — a `--clean` a meglévő táblákat eldobja):

```powershell
docker compose exec -T db pg_restore -U postgres -d mydatabase --clean --if-exists < db-backups\<fájl>.dump
```

A felhasználó / adatbázis neve a `.env`-ből jön (`POSTGRES_USER`, `POSTGRES_DB`). A mentés csak az adatbázist
tartalmazza: a feltöltött leletek és hangfelvételek a `backend\data\` alatt vannak, azt külön kell menteni.

## `meresek_2026-11/` — mérések (IDK-előadás, szakdolgozat 8. fejezet)

A futó rendszeren (Spring :8080 + DB-konténer) végzett mérések. Csak a Python standard könyvtárát használják
(`common.py`: SQL a konténerben `psql`-lel, REST a Springen), bármelyik venv-vel futnak, **a repó gyökeréből**.
A kimenetbe csak összesített szám kerül (betegnév, TAJ, leletszöveg nem); eredmények: `eredmenyek/`, összegzés:
[`jelentes.md`](meresek_2026-11/jelentes.md).

| Szkript | Mérés |
|---|---|
| `a_valos_leletek.py` | A) a DB összes leletének összesítése, laborsor-visszakereshetőség |
| `b_ujdonsagok.py` | B) forrásidézet-elutasítás és riasztás-visszavonás a futó API-n (szintetikus tesztbeteg) |
| `c_ismetelhetoseg.py` | C) ismételhetőség seedekkel (átnézés, laborkinyerés, csoportok) |
| `d_hibaturo.py` | D) hibatűrés: Ollama / voice / docproc leállítása feldolgozás közben |
| `e_tarhely.py` | E) tárhely-becslés (hang + PDF) |
| `wer.py`, `wer_ujrafuttatas.py`, `wer_szovegek.md` | F) beszédfelismerés szóhibaaránya felolvasott szövegeken |
| `g_orvos_terhe.py` | G) állítások betegenként típus / súlyosság / döntés szerint |
| `der.py`, `der_forgatokonyv.md`, `der_utmutato.md` | H) beszélő-hozzárendelés pontossága |
| `bitrata_proba.py` | 32 kbit/s-os Opus próba |

```powershell
python tools\meresek_2026-11\e_tarhely.py
python tools\meresek_2026-11\der.py szoveg --recording <id> --verbose
```

Környezeti változók: `MEDIAI_API` (alap `http://localhost:8080`), `MEDIAI_DB_CONTAINER` (alap
`mediai-assistent-db-1`).

A modell-szintű, szintetikus adaton futó mérések az [`ai-service/eval/`](../ai-service/eval/README.md) mappában vannak.
