# The environment tests/docker/run.sh runs the hook tests in; the checkout arrives on stdin.
FROM node:22-bookworm-slim AS node

FROM rust:1-slim-bookworm
COPY --from=node /usr/local/bin/node /usr/local/bin/node
RUN apt-get update \
  && apt-get install -y --no-install-recommends git jq procps python3 \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --create-home tester \
  && install -d -o tester /work
USER tester
WORKDIR /work

# The hook's dependencies, compiled here so a run needs no network and builds only the hook itself.
COPY --chown=tester hook/Cargo.toml hook/Cargo.lock hook/
RUN mkdir hook/src && touch hook/src/lib.rs && echo 'fn main() {}' > hook/src/main.rs \
  && cargo test --locked --no-run --manifest-path hook/Cargo.toml \
  && cargo build --locked --manifest-path hook/Cargo.toml \
  && rm -r hook/src

ENV LANG=C.UTF-8 CARGO_NET_OFFLINE=true ADECK_TEST_CONTAINER=1
# -m: sources get the current time, or cargo takes files older than the image for already built.
ENTRYPOINT ["bash", "-c", "tar -xmf - && exec bash tests/docker/entry.sh \"$@\"", "tests"]
