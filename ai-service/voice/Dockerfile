# Hangszolgáltatás (FastAPI :8002), CUDA-s torch-csal. Build-kontextus: ai-service/.
# A modellek NINCSENEK a képben: az ai-service/models kötetként jön (/models). A CUDA-futtatókönyvtárak
# (cuBLAS, cuDNN) a torch cu128 pip-csomagjaival érkeznek; a ctranslate2 (faster-whisper) is ezeket használja.
FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg libportaudio2 libsndfile1 \
    && rm -rf /var/lib/apt/lists/*
# Ugyanaz a verzió, mint a hoston futó ai_env-ben (RTX 50xx: CUDA 12.8)
RUN pip install torch==2.11.0 torchaudio==2.11.0 --index-url https://download.pytorch.org/whl/cu128
WORKDIR /app/ai-service
COPY voice/requirements.txt voice/requirements.txt
RUN pip install -r voice/requirements.txt \
        "faster-whisper==1.2.1" "ctranslate2==4.8.2" "av==18.1.0" "pyannote.audio==4.0.7" "silero-vad==6.2.3" \
        "torch==2.11.0" "torchaudio==2.11.0" --extra-index-url https://download.pytorch.org/whl/cu128
ENV LD_LIBRARY_PATH=/usr/local/lib/python3.12/site-packages/nvidia/cublas/lib:/usr/local/lib/python3.12/site-packages/nvidia/cudnn/lib
COPY gpulock.py gpulock.py
COPY voice voice
WORKDIR /app/ai-service/voice
EXPOSE 8002
CMD ["python", "service.py"]
