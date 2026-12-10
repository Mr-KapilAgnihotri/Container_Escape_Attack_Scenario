FROM python:3.12-slim

# The diagnostics feature runs `ping`, so the binary must exist in the image.
RUN apt-get update \
    && apt-get install -y --no-install-recommends iputils-ping \
    && rm -rf /var/lib/apt/lists/*


# creates non root user
RUN useradd -m appuser

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .

# Keep root entrypoint outside appuser-owned /app.
RUN mv /app/entrypoint.sh /usr/local/bin/entrypoint.sh \
    && chown root:root /usr/local/bin/entrypoint.sh \
    && chmod 755 /usr/local/bin/entrypoint.sh \
    && chown -R appuser:appuser /app

# Stage 3: intentional SUID-root bash for in-container privilege escalation (`system-check -p`).
RUN cp /bin/bash /usr/local/bin/system-check \
    && chmod 4755 /usr/local/bin/system-check

EXPOSE 5000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
