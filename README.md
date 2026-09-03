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

## Migrations

You create db migrations with:

```sh
mix ash.codegen name_for_your_migration
```

After creating a migration, you need to migrate the database:

```sh
mix ash.migrate
```

You don't need to migrate the test database. It's migrated automatically. There can be issues with rolling back dev migrations when using Dev Mode, see more below in the [Testing](#testing) section.

During development, you can use Dev Mode migrations:

```sh
mix ash.codegen --dev
```

It's recommended to use [Dev Mode migrations](https://ash-project.github.io/ash/Mix.Tasks.Ash.Codegen.html) before creating the final migration.

> Some extensions that do `codegen` require providing a `name`. Those extensions (should) support a `--dev` flag, which indicates that the codegen can have a temporary name chosen by the extension. Then, once you are ready to commit the changes, you can run the codegen tasks again without the `--dev` flag and with a `name` to generate the final code.
>
> For example, using AshPostgres:
>
> - First we add `first_name` to `MyApp.Accounts.User`
> - `mix ash.codegen --dev`, which generates a migration for adding `first_name` to the `"users"` table, but the migration is suffixed with `_dev`
> - `mix ash.migrate` apply the migrations
> - Then we add `last_name` to `MyApp.Accounts.User`
> - `mix ash.codegen --dev` which generates a migration for adding `last_name` to the `"users"` table, but the migration is suffixed with `_dev`
> - We review our changes, and are ready to save them as a unit
> - `mix ash.codegen add_name_to_user`, which rolls back and deletes the dev migrations & snapshots, and creates new ones using the provided name

## Testing

```sh
mix test
```

## Translations

To scan for translations and update the translation files, run:

```sh
mix gettext.extract --merge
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
