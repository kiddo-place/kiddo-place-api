defimpl AshJsonApi.ToJsonApiError, for: Kiddo.Accounts.Errors.ProfileRequired do
  def to_json_api_error(_error) do
    %AshJsonApi.Error{
      status_code: 403,
      code: "profile_required",
      title: "ProfileRequired",
      detail: "A profile must be created before this action can be performed.",
      meta: %{}
    }
  end
end

defimpl AshJsonApi.ToJsonApiError, for: Ash.Error.Changes.StaleRecord do
  def to_json_api_error(_error) do
    %AshJsonApi.Error{
      status_code: 409,
      code: "conflict",
      title: "Conflict",
      detail: "The record could not be updated because it is stale.",
      meta: %{}
    }
  end
end

defimpl AshJsonApi.ToJsonApiError, for: AshRateLimiter.LimitExceeded do
  def to_json_api_error(_error) do
    %AshJsonApi.Error{
      status_code: 429,
      code: "rate_limit_exceeded",
      title: "RateLimitExceeded",
      detail: "Rate limit exceeded",
      meta: %{}
    }
  end
end
