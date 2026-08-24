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
