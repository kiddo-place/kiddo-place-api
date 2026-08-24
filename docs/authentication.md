# Authentication

## SMS Authentication

Request a SMS code with:

```
POST /api/auth/sms/request_code

{
  "phone_number": "+49..."
}

->
{
  "status": "code_sent"
}
```

```sh
curl --json '{"phone_number":"."}' http://localhost:4000/api/auth/sms/request_code
```

```
POST /api/auth/sms/verify_code

{
  "phone_number": "+49...",
  "code": "..."
}

->
{
  "authentication": {
    "status": "success",
    "bearer": "..."
  }
}
```

```sh
curl --json '{"phone_number":".","code": "."}' http://localhost:4000/api/auth/sms/verify_code
```

Phone numbers must use E.164 format.

In development, no real SMS will be sent. You can use whatever phone number. The server logs will show the code you can use to verify.

There's also list of hardcoded phone numbers that don't send a real SMS for production. These are special numbers, for example so iOS App Store reviewers can test the login without a real phone number.

| Phone #       | Code   | Usage   |
| ------------- | ------ | ------- |
| +491234567890 | 123456 | Testing |

Production Bird Verify configuration uses `BIRD_VERIFY_API_KEY`. To use real SMS verification in production, change the config to `sms_mode: :production`.

```

```
