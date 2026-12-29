---
date: 2026-12-29
topic: Docker multi-stage + Compose app dan PostgreSQL dengan healthcheck
tags: [docker, compose, postgresql, ci, backup]
source: roadmap-devops
status: selesai
---

# Docker Multi-Stage + Compose: API dan PostgreSQL Baru Jalan Setelah Keduanya Sehat

## 1 Konsep

Dockerfile dan `compose.yaml` membagi tanggung jawab:

| Bagian | Tugas |
|---|---|
| `Dockerfile` multi-stage | Stage `build` memasang dependensi ke `/opt/venv`; stage `runtime` hanya membawa venv + kode, jalan sebagai user non-root `1001:1001`. |
| `compose.yaml` | Menyambungkan service `api` dan `db` (PostgreSQL) di satu network. `api` menunggu `db` sehat lewat `depends_on: condition: service_healthy`. |
| Healthcheck | `db` dicek dengan `pg_isready`; `api` dicek dengan request ke `/health`. `docker compose up --wait` tidak selesai sebelum healthcheck lolos. |
| Volume & port | Data DB di named volume `pgdata`. Port API hanya di-bind ke `127.0.0.1`; port DB tidak dibuka ke host. |

Kuncinya: container "running" belum tentu siap menerima request. Healthcheck + `depends_on` mencegah API start sebelum database bisa dipakai.

## Snippet

```dockerfile
# backend/Dockerfile (kerangka)
FROM python:3.12.8-slim-bookworm AS build
WORKDIR /build
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
RUN --mount=type=bind,source=requirements.txt,target=requirements.txt \
    --mount=type=cache,target=/root/.cache/pip \
    pip install --requirement requirements.txt

FROM python:3.12.8-slim-bookworm AS runtime
WORKDIR /app
COPY --from=build /opt/venv /opt/venv
COPY --chown=1001:1001 app ./app
USER 1001:1001
CMD ["python", "-m", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

```yaml
# compose.yaml (kerangka)
services:
  api:
    build: ./backend
    ports: ["127.0.0.1:8000:8000"]
    depends_on:
      db:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"]
  db:
    image: postgres:16.10-alpine3.22
    volumes: ["pgdata:/var/lib/postgresql/data"]
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U \"$$POSTGRES_USER\" -d \"$$POSTGRES_DB\""]
volumes:
  pgdata:
```

```bash
# jalankan stack dan tunggu sehat
docker compose up -d --build --wait
curl -fsS http://127.0.0.1:8000/health   # {"status":"ok","db":"ok"}

# backup format custom + checksum, lalu restore (menimpa DB)
bash scripts/backup.sh
bash scripts/restore.sh backups/papibros-<timestamp>.dump --yes
```

## Error yang dipecahkan

**Gejala:** `docker : The term 'docker' is not recognized...` dan `wsl --status` melaporkan WSL belum terpasang. Docker belum ada di laptop, jadi `docker build` dan `docker compose up` tidak bisa dijalankan lokal.

**Penyebab:** Docker Desktop + WSL2 belum terpasang (butuh hak admin saat instalasi). Config tetap bisa ditulis, tapi belum bisa dibuktikan jalan hanya dari mesin lokal.

**Solusi:** pisahkan validasi statis dan verifikasi runtime:

1. Validasi statis tanpa daemon: `hadolint backend/Dockerfile`, `actionlint .github/workflows/ci.yml`, `shellcheck scripts/*.sh`, `docker compose config --quiet` (binary Compose standalone), `ruff check .`, `pytest`.
2. Verifikasi nyata di GitHub Actions runner yang punya Docker: build image, `docker compose up -d --no-build --wait` dengan PostgreSQL, smoke `/health` + login demo, lalu uji backup → daftar user → restore → user penanda hilang (HTTP 401).
3. Error lint yang muncul diperbaiki di sumber: hadolint `DL3042` (pip cache) dijawab dengan cache mount BuildKit + komentar `# hadolint ignore=DL3042`; actionlint menemukan variabel loop tak terpakai (`for _ in ...`) dan `ls | head` yang rapuh (diganti `find | sort | tail`).

## Catatan

- `docker compose down -v` menghapus volume `pgdata`; jangan dipakai untuk stop biasa.
- Backup belum diuji restore = belum layak dipercaya. CI menjalankan backup dan restore sungguhan.
- Next: pasang Docker Desktop + WSL2, jalankan stack lokal sekali, baru lanjut manifest Kubernetes.
