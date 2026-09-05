# Obtain a signed ID Token for a unique mock user without an interactive login.
POST {{mock_oauth2_base_url}}/default/token
[BasicAuth]
mock_oauth2_client_id: secret
[Form]
grant_type: password
username: token-exchange-user-{{newUuid}}
password: ignored
nonce: e2e-nonce
scope: openid
HTTP 200
[Captures]
id_token: jsonpath "$.id_token"
[Asserts]
jsonpath "$.token_type" == "Bearer"
jsonpath "$.id_token" exists

# Exchange the ID token for access_token and refresh_token pair.
POST {{api_base_url}}/auth/token
[Form]
grant_type: urn:ietf:params:oauth:grant-type:token-exchange
subject_token_type: urn:ietf:params:oauth:token-type:id_token
subject_token: {{id_token}}
nonce: e2e-nonce
HTTP 200
[Captures]
access_token: jsonpath "$.access_token"
refresh_token: jsonpath "$.refresh_token"
[Asserts]
jsonpath "$.access_token" exists
jsonpath "$.refresh_token" exists
jsonpath "$.token_type" == "Bearer"

# Make a request with the first token.
GET {{api_base_url}}/v1/users/me
Authorization: Bearer {{access_token}}
Accept: application/vnd.api+json
HTTP 200
[Asserts]
jsonpath "$.data.id" isUuid

# Exchange the refresh token for a new token pair.
POST {{api_base_url}}/auth/token
[Form]
grant_type: refresh_token
refresh_token: {{refresh_token}}
HTTP 200
[Captures]
new_access_token: jsonpath "$.access_token"
new_refresh_token: jsonpath "$.refresh_token"
[Asserts]
jsonpath "$.access_token" exists
jsonpath "$.refresh_token" exists
jsonpath "$.token_type" == "Bearer"

# Make a request with the refreshed token.
GET {{api_base_url}}/v1/users/me
Authorization: Bearer {{new_access_token}}
Accept: application/vnd.api+json
HTTP 200
[Asserts]
jsonpath "$.data.id" isUuid

# Revoke the refresh token to logout the whole session's token chain.
POST {{api_base_url}}/auth/revoke
[Form]
token: {{new_refresh_token}}
HTTP 200
[Asserts]
body == ""

# Making a request with the exchanged access_token won't work anymore.
GET {{api_base_url}}/v1/users/me
Authorization: Bearer {{new_access_token}}
Accept: application/vnd.api+json
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "forbidden"

# Making a request with the initial access_token won't work anymore.
GET {{api_base_url}}/v1/users/me
Authorization: Bearer {{access_token}}
Accept: application/vnd.api+json
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "forbidden"
