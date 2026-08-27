# Architecture

The kiddo.place API is an Elixir app that uses Phoenix and Ash with Postgres. It uses AshJsonAPI to provide a JSON API without having to create controller modules for each resource.

It's a JSON REST API and offers no public frontend. The only UI that exists is for internal backoffice concerns.

Background jobs use Oban.
