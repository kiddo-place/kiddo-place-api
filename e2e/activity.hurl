# Obtain a signed ID Token for a unique mock user without an interactive login.
POST {{mock_oauth2_base_url}}/default/token
[BasicAuth]
mock_oauth2_client_id: secret
[Form]
grant_type: password
username: activity-user-{{newUuid}}
password: ignored
nonce: e2e-nonce
scope: openid
HTTP 200
[Captures]
id_token: jsonpath "$.id_token" redact
[Asserts]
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

# Complete onboarding before creating an activity.
POST {{api_base_url}}/v1/profiles
Authorization: Bearer {{access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "type": "profile",
    "attributes": {
      "display_name": "Hurl Activity User",
      "kids": ["Hurl Kid"],
      "invite_code": "HEYKIDDO"
    }
  }
}
HTTP 201
[Asserts]
jsonpath "$.data.type" == "profile"

# Create an activity with an embedded place, so this test does not depend on seed data.
POST {{api_base_url}}/v1/activities
Authorization: Bearer {{access_token}}
Accept: application/vnd.api+json
Content-Type: application/vnd.api+json
{
  "data": {
    "type": "activity",
    "attributes": {
      "new_place": {
        "name": "Hurl Playground",
        "address": {
          "street": "Test Street",
          "street_number": "1",
          "postal_code": "12345",
          "city": "Test City",
          "country": "Germany"
        },
        "latitude": 50.9251,
        "longitude": 6.9631
      },
      "note": "Created by Hurl",
      "kids": ["Hurl Kid"]
    }
  }
}
HTTP 201
[Asserts]
jsonpath "$.data.type" == "activity"
jsonpath "$.data.attributes.note" == "Created by Hurl"
jsonpath "$.data.attributes.kids[0]" == "Hurl Kid"
jsonpath "$.data.attributes.status" == "active"
jsonpath "$.data.attributes.place_snapshot.name" == "Hurl Playground"
jsonpath "$.data.id" isUuid
