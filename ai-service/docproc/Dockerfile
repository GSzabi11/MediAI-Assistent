# Dokumentum-feldolgozó (FastAPI :8001). Build-kontextus: ai-service/ (a gpulock.py a szülőmappában van).
FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
WORKDIR /app/ai-service
COPY docproc/requirements.txt docproc/requirements.txt
RUN pip install -r docproc/requirements.txt
COPY gpulock.py gpulock.py
COPY docproc docproc
WORKDIR /app/ai-service/docproc
EXPOSE 8001
CMD ["python", "app.py"]
