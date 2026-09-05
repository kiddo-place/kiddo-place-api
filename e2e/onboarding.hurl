# Obtain a signed ID Token for User A
POST {{mock_oauth2_base_url}}/default/token
[BasicAuth]
mock_oauth2_client_id: secret
[Form]
grant_type: password
username: profile-user-{{newUuid}}
password: ignored
nonce: e2e-nonce
scope: openid
HTTP 200
[Captures]
user_a_id_token: jsonpath "$.id_token"
[Asserts]
jsonpath "$.id_token" exists

# Exchange User A's ID Token for an access token.
POST {{api_base_url}}/auth/token
[Form]
grant_type: urn:ietf:params:oauth:grant-type:token-exchange
subject_token_type: urn:ietf:params:oauth:token-type:id_token
subject_token: {{user_a_id_token}}
nonce: e2e-nonce
HTTP 200
[Captures]
user_a_access_token: jsonpath "$.access_token"
[Asserts]
jsonpath "$.access_token" exists

# User A validates the static invite code.
POST {{api_base_url}}/v1/invite_codes/validate
Authorization: Bearer {{user_a_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "invite_code": "HEYKIDDO"
  }
}
HTTP 201
[Asserts]
jsonpath "$.valid" == true

# User A onboards with a static invite code.
POST {{api_base_url}}/v1/profiles
Authorization: Bearer {{user_a_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "type": "profile",
    "attributes": {
      "display_name": "User A E2E",
      "kids": [],
      "invite_code": "HEYKIDDO"
    }
  }
}
HTTP 201
[Asserts]
jsonpath "$.data.id" isUuid

# Get User A's invite code (friend code).
GET {{api_base_url}}/v1/users/me?include=friend_code
Authorization: Bearer {{user_a_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
HTTP 200
[Captures]
user_a_friend_code: jsonpath "$.included[0].attributes.code"
user_a_id: jsonpath "$.data.id"
user_a_profile_id: jsonpath "$.data.relationships.profile.data.id"
[Asserts]
jsonpath "$.included[0].attributes.code" exists

# Obtain a signed ID Token for User B.
POST {{mock_oauth2_base_url}}/default/token
[BasicAuth]
mock_oauth2_client_id: secret
[Form]
grant_type: password
username: profile-user-{{newUuid}}
password: ignored
nonce: e2e-nonce
scope: openid
HTTP 200
[Captures]
user_b_id_token: jsonpath "$.id_token"
[Asserts]
jsonpath "$.id_token" exists

# Exchange User B's ID Token for an access token.
POST {{api_base_url}}/auth/token
[Form]
grant_type: urn:ietf:params:oauth:grant-type:token-exchange
subject_token_type: urn:ietf:params:oauth:token-type:id_token
subject_token: {{user_b_id_token}}
nonce: e2e-nonce
HTTP 200
[Captures]
user_b_access_token: jsonpath "$.access_token"
[Asserts]
jsonpath "$.access_token" exists

# User B validates something wrong first
POST {{api_base_url}}/v1/invite_codes/validate
Authorization: Bearer {{user_b_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "invite_code": "_bogus"
  }
}
HTTP 201
[Asserts]
jsonpath "$.valid" == false

# User B validates User A's correct invite code.
POST {{api_base_url}}/v1/invite_codes/validate
Authorization: Bearer {{user_b_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "invite_code": "{{user_a_friend_code}}"
  }
}
HTTP 201
[Asserts]
jsonpath "$.valid" == true

# User B onboards with User A's invite code.
POST {{api_base_url}}/v1/profiles
Authorization: Bearer {{user_b_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "type": "profile",
    "attributes": {
      "display_name": "User B E2E",
      "kids": [],
      "invite_code": "{{user_a_friend_code}}"
    }
  }
}
HTTP 201
[Asserts]
jsonpath "$.data.id" isUuid

# Get User B's IDs.
GET {{api_base_url}}/v1/users/me
Authorization: Bearer {{user_b_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
HTTP 200
[Captures]
user_b_id: jsonpath "$.data.id"
user_b_profile_id: jsonpath "$.data.relationships.profile.data.id"

# User A sees a friend request from User B.
GET {{api_base_url}}/v1/friend_requests?include=sender_profile
Authorization: Bearer {{user_a_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
HTTP 200
[Captures]
friend_request_id: jsonpath "$.data[0].id"
[Asserts]
jsonpath "$.data[0].id" exists
jsonpath "$.data[0].attributes.status" == "pending"
jsonpath "$.included[?(@.id == '{{user_b_profile_id}}')].attributes.display_name" == "User B E2E"

# User A accepts the friend request.
PATCH {{api_base_url}}/v1/friend_requests/{{friend_request_id}}/accept
Authorization: Bearer {{user_a_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {}
}
HTTP 200
[Asserts]
jsonpath "$.data.id" exists
jsonpath "$.data.attributes.status" == "accepted"

# User A can see the friendship.
GET {{api_base_url}}/v1/friendships?include=requester_profile,recipient_profile
Authorization: Bearer {{user_a_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
HTTP 200
[Asserts]
jsonpath "$.data[0].id" exists
jsonpath "$.included[?(@.id == '{{user_b_profile_id}}')].attributes.display_name" == "User B E2E"

# User B can see the friendship.
GET {{api_base_url}}/v1/friendships?include=recipient_profile,requester_profile
Authorization: Bearer {{user_b_access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
HTTP 200
[Asserts]
jsonpath "$.data[0].id" exists
jsonpath "$.included[?(@.id == '{{user_a_profile_id}}')].attributes.display_name" == "User A E2E"
