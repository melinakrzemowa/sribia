# Keep OTP on a patched release: 28.5.0.6-.9 fixed the inet driver overflow and the
# TLS client bugs of autumn 2026 (CVE-2026-75538, CVE-2026-89422, CVE-2026-94200 and,
# only in 28.5.0.9, CVE-2026-124286: a TLS 1.2 client accepted a server without a
# certificate).
# The tag must exist on hexpm/elixir, and the release image below uses the same
# Debian snapshot.
FROM hexpm/elixir:1.19.7-erlang-28.5.0.9-debian-bookworm-20261123-slim AS build

# install build dependencies
RUN apt-get update && \
  apt-get install -y locales && \
  echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen && \
  locale-gen

ENV LC_ALL="en_US.UTF-8"

RUN apt-get install -y npm git python3

# prepare build dir
WORKDIR /app

# install hex + rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# set build ENV
ENV MIX_ENV=prod

# install mix dependencies
COPY mix.exs mix.lock ./
COPY config config
RUN mix do deps.get, deps.compile

# build assets
COPY priv priv
COPY assets assets
RUN npm --prefix ./assets ci --progress=false --no-audit --loglevel=error

RUN mix esbuild default --minify
RUN mix phx.digest

# compile and build release
COPY lib lib
# uncomment COPY if rel/ exists
# COPY rel rel
RUN mix do compile, release

# prepare release image
FROM debian:bookworm-20261123-slim AS app

# install build dependencies
RUN apt-get update && \
  apt-get install -y locales && \
  echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen && \
  locale-gen

ENV LC_ALL="en_US.UTF-8"

RUN apt-get install -y openssl

WORKDIR /app

COPY --from=build /app/_build/prod/rel/abyss ./

ENV HOME=/app

CMD ["bin/abyss", "start"]
