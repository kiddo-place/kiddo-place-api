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
id_token: jsonpath "$.id_token" redact
[Asserts]
jsonpath "$.token_type" == "Bearer"
jsonpath "$.id_token" exists

# Exchange the mock provider's ID Token for an API token pair.
POST {{api_base_url}}/auth/token
[Form]
grant_type: urn:ietf:params:oauth:grant-type:token-exchange
subject_token_type: urn:ietf:params:oauth:token-type:id_token
subject_token: {{id_token}}
nonce: e2e-nonce
HTTP 200
[Captures]
access_token: jsonpath "$.access_token" redact
[Asserts]
jsonpath "$.access_token" exists
jsonpath "$.refresh_token" exists
jsonpath "$.token_type" == "Bearer"
