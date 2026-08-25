# Authentication

## SMS Authentication

SMS Authentication uses a 2 API calls:

1. A call to `/auth/sms/request_code` to request the OTP to a phone number
2. A call to `/auth/token` with a custom OIDC grant type to verify the OTP

The phone number must always be provided in E.164 format.

After successful authentication, an access token will be returned. The user is automatically created if they don't yet exist.

### Request a code

```sh
curl http://localhost:4000/auth/sms/request_code \
  --json '{"phone_number":"+491234567890"}'
```

Response:

```json
{
  "data": {
    "status": "code_sent"
  }
}
```

### Verify a code

```sh
curl http://localhost:4000/auth/token \
  --data-urlencode "grant_type=https://api.kiddo.place/auth/grant-type/sms-otp" \
  --data-urlencode "phone_number=+491234567890" \
  --data-urlencode "code=123456"
```

Response:

```json
{
  "access_token": "ey...",
  "token_type": "Bearer",
  "expires_in": 604800
}
```

### SMS Auth in Development

In development, no real SMS will be sent. You can use whatever phone number. The OTP code will be logged to the console.

### Testing phone numbers

There's also list of hardcoded phone numbers that don't send a real SMS. These testing phone numbers are also used in production. They are used for example for Apple App Store Reviewers, so they can test the login without a real phone number.

| Phone #       | Code   | Usage   |
| ------------- | ------ | ------- |
| +491234567890 | 123456 | Testing |

### SMS Verification Provider

We use Bird Verify as SMS verification. Set the env var `BIRD_VERIFY_API_KEY`. To use real SMS verification in production, change the config to `sms_mode: :production`.

## Social Auth

Social Auth uses an OIDC Token Exchange. It supports Google and Apple ID Tokens. The app uses social providers to get an ID Token and a Nonce, sends them to the token exchange endpoint, and an access token will be returrned. The user is automatically created if they don't yet exist.

The identity provider (Apple or Google) is extracted from the ID Token. No need to pass it down.

Requires the env vars `GOOGLE_CLIENT_ID` and `APPLE_CLIENT_ID`.

### Exchange a Token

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
  "token_type": "Bearer",
  "expires_in": 604800
}
```

## Errors

### SMS Request: Invalid Phone Number

```json
{
  "error": {
    "code": "invalid_request"
  }
}
```

### SMS Token Exchange Grant: Invalid or Expired Code

```json
{
  "error": "invalid_grant",
  "error_description": "The SMS verification code is invalid or expired."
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
