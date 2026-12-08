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

# Let appuser own /app create sql file at runtime
RUN chown -R appuser:appuser /app

USER appuser
EXPOSE 5000


# running the app with gunicron.
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "server:app"]



