FROM python:3.12-slim

# ping for diagnostics, gosu for entrypoint drop, curl/gnupg/ca-certificates for Docker APT repo.
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
       iputils-ping gosu ca-certificates curl gnupg \
    && rm -rf /var/lib/apt/lists/*

# Stage 4 enabler
RUN install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://download.docker.com/linux/debian/gpg \
       | gpg --dearmor -o /etc/apt/keyrings/docker.gpg \
    && chmod a+r /etc/apt/keyrings/docker.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
       > /etc/apt/sources.list.d/docker.list \
    && apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends docker-ce-cli \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m appuser

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .

# Keep root entrypoint outside appuser-owned /app and unreadable by appuser
RUN mv /app/entrypoint.sh /usr/local/bin/entrypoint.sh \
    && chown root:root /usr/local/bin/entrypoint.sh \
    && chmod 700 /usr/local/bin/entrypoint.sh \
    && chown -R appuser:appuser /app

# SUID-root bash for stage 3
RUN cp /bin/bash /usr/local/bin/system-check \
    && chmod 4755 /usr/local/bin/system-check

EXPOSE 5000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
