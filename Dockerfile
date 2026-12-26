FROM python:3.12-slim

LABEL org.opencontainers.image.title="mediaMender" \
      org.opencontainers.image.description="Plex media safety, metadata health, timestamp repair, and library refresh" \
      org.opencontainers.image.url="https://github.com/LiftbridgeLabs/mediamender" \
      org.opencontainers.image.source="https://github.com/LiftbridgeLabs/mediamender" \
      org.opencontainers.image.documentation="https://github.com/LiftbridgeLabs/mediamender/blob/main/README.md" \
      org.opencontainers.image.vendor="LiftbridgeLabs"

# util-linux: provides the mountpoint binary for health checks, and setpriv,
# which entrypoint.sh uses to drop privileges
RUN apt-get update && apt-get install -y --no-install-recommends \
    util-linux \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd -r appgroup && useradd -r -g appgroup appuser

WORKDIR /app
RUN mkdir -p /app/data && touch /app/data/config.yml

COPY requirements.txt .
# pip has done its job once the packages are in. The copy in the base image has a
# known security problem and nothing uses it while running, so it goes.
RUN pip install --no-cache-dir --only-binary=:all: -r requirements.txt \
    && python -m pip uninstall -y pip \
    && rm -rf "$(python -c 'import ensurepip, os; print(os.path.dirname(ensurepip.__file__))')"

COPY app.py worker.py entrypoint.sh ./
COPY src ./src
COPY static ./static
COPY templates ./templates
COPY tools ./tools

RUN chmod +x /app/entrypoint.sh && \
    chown -R appuser:appgroup /app

EXPOSE 8222 8223

# entrypoint.sh drops privileges to PUID/PGID via setpriv
ENTRYPOINT ["/app/entrypoint.sh"]
CMD ["gunicorn", "--bind", "0.0.0.0:8222", "--workers", "1", "--threads", "8", "--timeout", "120", "app:app"]
