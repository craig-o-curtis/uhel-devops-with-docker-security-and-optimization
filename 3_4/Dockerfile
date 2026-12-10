# Docker CLI + git only (no daemon inside), pinned by digest
FROM docker:29.10.1-cli@sha256:960ff7847fdf81be967b26b92fb38d89a2c887452d9c4e235e82b39737183967

COPY --chmod=755 builder.sh /usr/local/bin/builder.sh

ENTRYPOINT ["builder.sh"]