# Authentication

## OTP Authentication

OTP authentication uses two API calls:

1. A call to `/auth/verifications` to request a verification code
2. A call to `/auth/token` with a custom OAuth grant type to verify the code

SMS recipients must always be provided in E.164 format.

After successful authentication, a token pair will be returned. The user is automatically created if they don't yet exist.

### Request a verification code

Attention: Rate limited to 10 verifications in 10 minutes.

```sh
curl http://localhost:4000/auth/verifications \
  --json '{"recipient":"+491110001234"}'
```

Response:

```json
{
  "data": {
    "id": "verification-uuid",
    "status": "pending",
    "expires_at": "2026-08-26T12:00:00Z"
  }
}
```

### Verify a code

```sh
curl http://localhost:4000/auth/token \
  --data-urlencode "grant_type=https://api.kiddo.place/auth/grant-type/otp-verification" \
  --data-urlencode "verification_id=verification-uuid" \
  --data-urlencode "code=937283"
```

Response:

```json
{
  "access_token": "ey...",
  "refresh_token": "...",
  "token_type": "Bearer",
  "expires_in": 3600,
  "refresh_token_expires_in": 31536000
}
```

### OTP Auth in Development

In development, no real SMS will be sent. You can use any valid phone number. The verification code will be logged to the console, and stored in the verifications table.

### Testing recipients

There is also a list of configured test recipients that don't send a real SMS. These recipients are also used in production, for example so Apple App Store reviewers can test login without a real phone number.

| Phone #       | Code   | Usage            |
| ------------- | ------ | ---------------- |
| +491110001234 | 937283 | App Store Review |

### SMS Verification Provider

We use Bird Verify as the production SMS provider. Set the env var `BIRD_VERIFY_API_KEY`. Real SMS verification is only enabled with the config `verification_mode: :production`.

## Social Auth

Social Auth uses an OIDC Token Exchange. It supports Google and Apple ID Tokens. The app uses social providers to get an ID Token and a Nonce, sends them to the token exchange endpoint, and an access token will be returrned. The user is automatically created if they don't yet exist.

The identity provider (Apple or Google) is extracted from the ID Token. No need to pass it down.

Requires the env vars `OAUTH_GOOGLE_CLIENT_ID` and `OAUTH APPLE_CLIENT_ID`.

The project has [`mock-oauth2-server`](https://github.com/navikt/mock-oauth2-server) (see `compose.yaml`) that can be used to obtain an ID Token that can be exchanged for credentials. This should only be enabled in dev and when testing. It's only enabled when `OAUTH_MOCK_OAUTH2_CLIENT_ID=mock_oauth2_client_id` is set

### Exchange an ID Token

```sh
curl http://localhost:4000/auth/token \
  --data-urlencode "grant_type=urn:ietf:params:oauth:grant-type:token-exchange" \
  --data-urlencode "subject_token_type=urn:ietf:params:oauth:token-type:id_token" \
  --data-urlencode "subject_token=$ID_TOKEN" \
  --data-urlencode "nonce=$NONCE"
```

Response:

```json
{
  "access_token": "ey...",
  "refresh_token": "...",
  "token_type": "Bearer",
  "expires_in": 3600,
  "refresh_token_expires_in": 31536000
}
```

## Refreshing an access token

Access Tokens are short lived. They need to be refreshed using the refresh_token.

```sh
curl http://localhost:4000/auth/token \
  --data-urlencode "grant_type=refresh_token" \
  --data-urlencode "refresh_token=$REFRESH_TOKEN"
```

Response:

```json
{
  "access_token": "ey...",
  "refresh_token": "...",
  "token_type": "Bearer",
  "expires_in": 3600,
  "refresh_token_expires_in": 31536000
}
```

## Revoking a Token

Makes it so that a token (either access token or refresh token) cannot be used anymore.

The `token_type_hint` isn't required, and the endpoint will automatically detect if the token to revoke is an access_token or a refresh_token.

### Revoking a refresh token

Will revoke the entire refresh token chain and related access tokens. Basically what you want for a logout.

```sh
curl http://localhost:4000/auth/revoke \
  --data-urlencode "token=$TOKEN" \
  --data-urlencode "token_type_hint=refresh_token"
```

### Revoking an access token

Will only revoke the access token, not the refresh token!

```sh
curl http://localhost:4000/auth/revoke \
  --data-urlencode "token=$TOKEN" \
  --data-urlencode "token_type_hint=access_token"
```

## Profile creation

After the first login, a user is created, but not yet a profile. To complete the registration and perform API requests, a profile for the current user needs to be created first.

## Errors

### Verification Request: Invalid Recipient

```json
{
  "error": {
    "code": "invalid_request"
  }
}
```

### OTP Token Exchange Grant: Invalid, Expired, or Unusable Code

```json
{
  "error": "invalid_grant",
  "error_description": "The verification code is invalid, expired, or no longer usable."
}
```

### ID Token Exchange Grant: Missing Nonce or Subject Token

```json
{
  "error": "invalid_request",
  "error_description": "Missing required parameter: nonce."
}
```

### ID Token Exchange Grant: Invalid ID Token

```json
{
  "error": "invalid_grant",
  "error_description": "The subject token is invalid or expired."
}
```

### Token Exchange Grant: Unexpected

```json
{
  "error": "server_error",
  "error_description": "Unable to issue an access token."
}
```

### Refresh Token Grant: Token revoked or resubmitted

When the same refresh token is submitted twice, the whole refresh token chain and all its access tokens will be revoked as security mechanism to detect and prevent stolen refresh tokens.

```json
{
  "error": "invalid_grant",
  "error_description": "The refresh token is invalid or has been revoked."
}
```
