# kiddo.place API

The API for the kiddo.place app. An app that makes it easier to parents to plan playdates for their kids.

See the `docs/` directory for additional docs, reminders, random stuff.

## Getting started

### Setup

This is an Elixir + Phoenix + Ash app.

You need:

- Latest Elixir and Erlang (see `mise.toml`)
- Postgres 18 (see `compose.yaml`)
- An LSP for your editor, if you want, like [expert](https://expert-lsp.org/docs). Use and configure whatever LSP you want to use by yourself.

To get Elixir and Erlang with mise:

```sh
mise install
```

The install dependencies etc:

```sh
mix setup
```

### Local development

Start the DB:

```sh
docker compose up -d
```

Start the server:

```sh
mix phx.server
```

Or inside IEx:

```sh
iex -S mix phx.server
```

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

To run tests:

```sh
mix test
```

To authenticate in development, you can use any phone number. It will not send a real SMS, and instead print the verification code to the server logs. See more in [docs/authentication.md](./docs/authentication.md).

## Testing

```sh
mix test
```

### Errors after using dev migrations

When you're using `mix ash.codegen --dev` to generate development migrations, and then later finalize your migrations with `mix ash.codegen my_migration`, it's possible that suddenly tests return an error like this:

```console
$ mix test
Getting extensions in current project...
Running setup for AshPostgres.DataLayer...
** (Mix) Setup failed with the following errors:

  • AshPostgres.DataLayer: ERROR 42703 (undefined_column) column "locale" of relation "profiles" does not exist
```

In this case you can just reset the test database:

```sh
MIX_ENV=test mix ecto.reset
```

## API Docs

See: http://localhost:4000/v1/swaggerui

For the auth api, see docs here: [docs/authentication.md](./docs/authentication.md)

## Notes

- [Phoenix Docs](https://phoenix.hexdocs.pm)
- [Ash Docs](https://ash.hexdocs.pm)
- [Ash API Reference](https://ash.hexdocs.pm/api-reference.html)
- [docs/architecture.md](./docs/architecture.md)
- [docs/code-guidelines.md](./docs/code-guidelines.md)
- [docs/decision-log.md](./docs/decision-log.md)
