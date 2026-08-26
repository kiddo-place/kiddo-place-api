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
