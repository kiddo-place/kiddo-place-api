# Code Guidelines

## Elixir

- Write idiomatic Elixir, idiomatic Phoenix and idiomatic Ash.
- Review your code for any non-idiomatic usage or breaking out of the framework. When found, check the docs if there's a more idiomatic way to write it. Especially Ash has lots of built-in stuff.
- When installing dependencies, make sure to always use the latest version.

## Ash + Phoenix

- Controllers should only care about HTTP, and delegate any business logic to the domain/resources, basically like a service call.

## API Design

- Field names should be `snake_case`.
- URLs should use `snake_case`.
- Prefer enums over booleans (e.g. not `"active": true` but `"status": "active" | "inactive"`).
- Date/Datetime fields should have a `_at` suffix and be an UTC ISO Timestamp.
- Group fields when they depend on each other. For example, when a field is only defined when another field is defined, they should be grouped into a nullable object, instead of documenting when the field is set and when it's not.
- For empty fields, use `null` instead of omitting the field.
- Async processes should be its own resource. Example: a subscription cancellation shouldn't be a `PATCH /subscriptions/:id` or `POST /subscriptions/:id/cancel`, but a `POST /subscription_cancellation`. Because cancellations can be undone, and a subscription could have many cancellations.
- User references should not use "by", for example not `invited_by_id`, but instead `inviter_id`. By doing this, the user basically gets a role name in the context of the resource, if a role name is necessary to distinguish the user's role in the resource.

## Testing

- Each resource action should have at least one test, but will likely have multiple. Group resource tests in describe blocks by action. One test file per resource.
- Each API endpoint shoud have at least one API test, but will likely have multiple. Group API endpoints in describe blocks by endpoint. One test file per API resource.
- Only create controller tests for actual controller modules.
- A domain interface should have a high-level test (like a smoketest) for each interface function, meaning not test implementation details.
- Use Ash Generators for test factories.
- Look at the existing tests for resources/API routes and do it the same way.
- Ash Action Extensions like Changes, Reactors, Preparations etc don't necessarily need a unit test, only when they're specifically meant to be reusable. Their behavior can be tested as part of the action they're used in.

## 3rd party services

- Best case, development doesn't need to rely on 3rd party services.
  - Example: SMS verification. In development this can be faked locally.
  - Example: S3. In development this can be minio in the docker compose. If a public URL is required, a cloudflare tunnel can be used and the tunnel URL can be parsed from the docker logs in the dev server.
- This means that API Keys for 3rd party services shouldn't be required locally.
- There should be an env var toggle to use the 3rd party service in development.
- Some services might not be possible to just omit locally.
