defimpl AshJsonApi.ToJsonApiError, for: Kiddo.Accounts.Errors.ProfileRequired do
  def to_json_api_error(error) do
    %AshJsonApi.Error{
      status_code: 403,
      code: "profile_required",
      title: "ProfileRequired",
      detail: Exception.message(error),
      meta: %{}
    }
  end
end

defimpl AshJsonApi.ToJsonApiError, for: Ash.Error.Changes.StaleRecord do
  def to_json_api_error(error) do
    %AshJsonApi.Error{
      status_code: 409,
      code: "conflict",
      title: "Conflict",
      detail: Exception.message(error),
      meta: %{}
    }
  end
end

defimpl AshJsonApi.ToJsonApiError, for: AshRateLimiter.LimitExceeded do
  def to_json_api_error(error) do
    %AshJsonApi.Error{
      status_code: 429,
      code: "rate_limit_exceeded",
      title: "RateLimitExceeded",
      detail: Exception.message(error),
      meta: %{}
    }
  end
end
