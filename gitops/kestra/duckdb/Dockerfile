# DuckDB CLI and extensions for the Kestra Pod (ADR gitops/0004).
# Result: /dist/bin/duckdb and /dist/extensions/v<version>/linux_<arch>/*.duckdb_extension,
# plus busybox (sh, cp) for the initContainer. Build needs the internet; the cluster does not.
ARG DUCKDB_VERSION=2.0.0

FROM docker.io/duckdb/duckdb:${DUCKDB_VERSION} AS build
# Distroless: no shell, so use exec form. extension_directory puts the files in /ext.
RUN ["/duckdb", "-bail", "-c", "SET extension_directory = '/ext'; INSTALL httpfs; INSTALL postgres; LOAD httpfs; LOAD postgres;"]

FROM docker.io/library/busybox:1.37.0
COPY --from=build /duckdb /dist/bin/duckdb
COPY --from=build /ext /dist/extensions
