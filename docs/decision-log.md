# Decision Log

## Elixir + Phoenix + Ash

Simply awesome developer experience for writing robust servers with lots of batteries included. Ash is great for writing backends in a declarative style.

# Calling the app `Kiddo`

I decided to call the Elixir app `Kiddo` and not `KiddoPlace` just to make it shorter, type less, and make lines shorter.

## JSON API

GraphQL would add complexity that we don't need. There's only one app that consumes the API. While the API should stay restful, the API can be optimized for the kiddo.place app.

Also restful JSON APIs have a better development experience.

## Bird for SMS Verification

EU SaaS, simple API, good pricing.

## OIDC spec for auth endpoints

ash_authentication isn't super optimized for API authentication. It shines more when it comes to browser authentication. The library's authentication API is a bit... weird IMHO and not very standard. So the `/auth` endpoints mimic OIDC standards.

## Custom OAuth Grant for OTP Verification

I know custom OIDC grants aren't super recommended because of the possible security risks by crafting your own OIDC grants. Our API is not open for the public, we don't have 3rd party clients, so the risk is lower. Using the same token exchange endpoint simplifies the code.

## Rolling our own Refresh Tokens

As of writing this, ash_authentication doesn't support refresh tokens, only access tokens. While we could simply have long-lived access tokens, we also want to provide users with good security and privacy standards. Thus we're implementing refresh tokens with all the common security guidance around them (revokation on reuse etc), and short-lived access tokens.

## Querying places with PostGIS vs. Geohashes

PostGIS makes querying places simple, but requires the postgis extension. The official docker postgres image doesn't bundle the postgis extension, and the official postgis image isn't available for ARM, so the mac needs to emulate. That's annoying but fine I guess for local development. Geohashes would remove the need for the postgis extension, but add more query complexity. PostGIS is commonly available as installable extension in managed postgres.

## Friend Codes to add a user as friend

Searching a user by their name isn't very privacy friendly. We can't use the phone number because not everyone logs in with SMS. The easiest approach is that each user has a friend code that they can share with their friends.
