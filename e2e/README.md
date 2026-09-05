# API End-to-End Tests

The API end-to-end tests use [Hurl](https://hurl.dev) and the
[mock-oauth2-server](https://github.com/navikt/mock-oauth2-server) service.

## How to run

- Make sure the app is running
- Make sure the mock oauth2 server is running (see docker compose)

Run the full suite:

```sh
mise run e2e
```

Run hurl individually. See docs for options: https://hurl.dev/docs

```sh
hurl e2e/some_test.hurl
```

## Variables

You can change variables (like API Base URL) in `.env.`, see `.env.example` as a reference. It's the variables starting with `HURL_VARIABLE`.
