FROM debian:bookworm-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends gnucobol3 && rm -rf /var/lib/apt/lists/*
COPY pricing.cob /src/pricing.cob
RUN cobc -x -free -o /pricing /src/pricing.cob
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends libcob4 && rm -rf /var/lib/apt/lists/*
COPY --from=build /pricing /pricing
USER 65532:65532
ENTRYPOINT ["/pricing"]
