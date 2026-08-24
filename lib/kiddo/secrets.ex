defmodule Kiddo.Secrets do
  use AshAuthentication.Secret

  def secret_for(
        [:authentication, :tokens, :signing_secret],
        Kiddo.Accounts.User,
        _opts,
        _context
      ) do
    Application.fetch_env(:kiddo, :token_signing_secret)
  end
end
