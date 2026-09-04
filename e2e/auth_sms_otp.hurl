# Initialize a SMS verification with test phone number
POST {{api_base_url}}/auth/verifications
Accept: application/vnd.api+json
Content-Type: application/json
{
    "recipient": "+491234567890"
}
HTTP 201
[Captures]
verification_id: jsonpath "$.data.id"
[Asserts]
jsonpath "$.data.id" exists
jsonpath "$.data.status" == "pending"
jsonpath "$.data.expires_at" exists

# Exchange the verification code for an API token pair.
POST {{api_base_url}}/auth/token
[Form]
grant_type: https://api.kiddo.place/auth/grant-type/otp-verification
verification_id: {{verification_id}}
code: 123456
HTTP 200
[Asserts]
jsonpath "$.access_token" exists
jsonpath "$.refresh_token" exists
jsonpath "$.token_type" == "Bearer"
