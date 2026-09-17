ARG ELIXIR_VERSION=1.20.3
ARG OTP_VERSION=29
ARG BUILDER_IMAGE=elixir:${ELIXIR_VERSION}-otp-${OTP_VERSION}-slim
ARG RUNNER_IMAGE=debian:trixie-slim

FROM ${BUILDER_IMAGE} AS build

ENV MIX_ENV=prod

WORKDIR /app

RUN apt-get update -y \
    && apt-get install -y --no-install-recommends build-essential ca-certificates git \
    && rm -rf /var/lib/apt/lists/*

RUN mix local.hex --force && mix local.rebar --force

COPY mix.exs mix.lock ./
RUN mix deps.get --only prod

COPY config config
RUN mix deps.compile

COPY lib lib
COPY priv priv
COPY assets assets

RUN mix compile
RUN mix assets.deploy
RUN mix release

FROM ${RUNNER_IMAGE} AS runner

RUN apt-get update -y \
    && apt-get install -y --no-install-recommends ca-certificates libncurses6 libstdc++6 openssl \
    && rm -rf /var/lib/apt/lists/*

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PHX_SERVER=true

WORKDIR /app
RUN chown nobody:root /app

COPY --from=build --chown=nobody:root /app/_build/prod/rel/kiddo ./

USER nobody

EXPOSE 4000

CMD ["/bin/sh", "-c", "/app/bin/kiddo eval 'Kiddo.Release.migrate()' && exec /app/bin/kiddo start"]
