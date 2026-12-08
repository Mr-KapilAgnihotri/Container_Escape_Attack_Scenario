# ============================================================================
# Image for the Operations Diagnostics Portal (the vulnerable web app).
# NOTE: this image is intentionally innocent. The ESCAPE weakness is NOT here -
# it is added at RUN time by docker-compose.yml (the mounted Docker socket).
# ============================================================================
FROM python:3.12-slim

# The diagnostics feature runs `ping`, so the binary must exist in the image.
RUN apt-get update \
    && apt-get install -y --no-install-recommends iputils-ping \
    && rm -rf /var/lib/apt/lists/*

# Create a NON-root user. The app runs as this user, which leaves room for the
# in-container privilege-escalation step (Stage 3) later. The app needs no root.
RUN useradd -m appuser

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .

# Let appuser own /app so the app can create its SQLite file at runtime.
RUN chown -R appuser:appuser /app

USER appuser
EXPOSE 5000

# Serve with gunicorn. "server:app" means: the `app` object in server.py.
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "server:app"]
