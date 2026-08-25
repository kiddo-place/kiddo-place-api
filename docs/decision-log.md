# Decision Log

## Elixir + Phoenix + Ash

Simply awesome developer experience for writing robust servers with lots of batteries included. Ash is great for writing backends in a declarative style.

## JSON API

GraphQL would add complexity that we don't need. There's only one app that consumes the API. While the API should stay restful, the API can be optimized for the kiddo.place app.

Also restful JSON APIs have a better development experience.

## Bird for SMS Verification

EU SaaS, simple API, good pricing.

## Custom OIDC Grant for SMS OTPs

I know custom OIDC grants aren't super recommended because of the possible security risks by crafting your own OIDC grants. Our API is not open for the public, we don't have 3rd party clients, so the risk is lower. Using the same token exchange endpoint simplifies the code.
