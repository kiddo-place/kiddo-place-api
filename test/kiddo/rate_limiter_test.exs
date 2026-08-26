defmodule Kiddo.RateLimiterTest do
  use ExUnit.Case, async: true

  test "creates an opaque HMAC key from the IP address" do
    key = Kiddo.RateLimiter.verification_key(nil, %{ip_address: {127, 0, 0, 1}})
    equivalent_key = Kiddo.RateLimiter.verification_key(nil, %{ip_address: "127.0.0.1"})
    other_key = Kiddo.RateLimiter.verification_key(nil, %{ip_address: {127, 0, 0, 2}})

    assert key == equivalent_key
    refute key == other_key
    refute String.contains?(key, "127.0.0.1")
  end
end
