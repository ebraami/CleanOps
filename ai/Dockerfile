FROM python:3.12-slim

WORKDIR /app

# OpenCV / Pillow runtime libraries
RUN apt-get update && apt-get install -y --no-install-recommends \
    libgl1 \
    libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

COPY ai/inference/requirements.txt ai/inference/requirements.txt
RUN pip install --no-cache-dir --index-url https://download.pytorch.org/whl/cpu torch torchvision && \
    pip install --no-cache-dir -r ai/inference/requirements.txt

COPY ai/inference ai/inference
COPY ai/models ai/models

# Override to swap in new weights without code changes
ENV MODEL_PATH=/app/ai/models/yolov8n_cleanops_best.pt

EXPOSE 8000

CMD ["sh", "-c", "uvicorn ai.inference.app:app --host 0.0.0.0 --port ${PORT:-8000}"]
