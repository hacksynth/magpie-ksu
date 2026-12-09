FROM ghcr.io/yetone/magpie:latest AS magpie

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd -u 65532 -M -d /config/home nonroot \
 && mkdir -p /config/home && chown -R 65532 /config
COPY --from=magpie /magpie /magpie
COPY start.sh /start.sh
ENV HOME=/config/home XDG_CONFIG_HOME=/config XDG_CACHE_HOME=/config/cache \
    XDG_DATA_HOME=/config/data XDG_STATE_HOME=/config/state
USER 65532
EXPOSE 3425
HEALTHCHECK CMD ["/magpie", "healthcheck"]
ENTRYPOINT ["/bin/bash", "/start.sh"]
