# Code Guidelines

## Elixir

- Write idiomatic Elixir, idiomatic Phoenix and idiomatic Ash.
- Review your code for any non-idiomatic usage or breaking out of the framework. When found, check the docs if there's a more idiomatic way to write it. Especially Ash has lots of built-in stuff.
- When installing dependencies, make sure to always use the latest version.

## API Design

- Field names should be `snake_case`.
- URLs should use `snake_case`.
- Prefer enums over booleans (e.g. not `"active": true` but `"status": "active" | "inactive"`).
- Date/Datetime fields should have a `_at` suffix and be an UTC ISO Timestamp.
- Group fields when they depend on each other. For example, when a field is only defined when another field is defined, they should be grouped into a nullable object, instead of documenting when the field is set and when it's not.
- For empty fields, use `null` instead of omitting the field.
- Async processes should be its own resource. Example: a subscription cancellation shouldn't be a `PATCH /subscriptions/:id` or `POST /subscriptions/:id/cancel`, but a `POST /subscription_cancellation`. Because cancellations can be undone, and a subscription could have many cancellations.

## 3rd party services

- Best case, development doesn't need to rely on 3rd party services.
  - Example: SMS verification. In development this can be faked locally.
  - Example: S3. In development this can be minio in the docker compose. If a public URL is required, a cloudflare tunnel can be used and the tunnel URL can be parsed from the docker logs in the dev server.
- This means that API Keys for 3rd party services shouldn't be required locally.
- There should be an env var toggle to use the 3rd party service in development.
- Some services might not be possible to just omit locally.
