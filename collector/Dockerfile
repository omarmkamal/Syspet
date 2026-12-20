FROM debian:bookworm-slim

RUN apt-get update && \
    apt-get install -y --no-install-recommends bash gawk procps coreutils && \
    rm -rf /var/lib/apt/lists/* && \
    groupadd -g 1000 syspet && \
    useradd -u 1000 -g 1000 -M -s /bin/bash syspet

WORKDIR /app
COPY --chown=syspet:syspet senses.sh /app/senses.sh
RUN chmod 755 /app/senses.sh

USER syspet
ENTRYPOINT ["/app/senses.sh"]

