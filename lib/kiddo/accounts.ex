defmodule Kiddo.Accounts do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    error_handler {Kiddo.JsonApiErrorHandler, :handle_error, []}

    routes do
      base_route "/users", Kiddo.Accounts.User do
        get :me, route: "/me"
        patch :update, route: "/me", read_action: :me
        delete :destroy, route: "/me", read_action: :me
      end

      base_route "/profiles", Kiddo.Accounts.Profile do
        post :create
        patch :update
      end
    end
  end

  resources do
    resource Kiddo.Accounts.Auth.Session do
      define :get_session_by_id,
        action: :get_by_id,
        args: [:id],
        get?: true,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
        ]

      define :revoke_session,
        action: :revoke,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
        ]

      define :issue_session_for_user,
        action: :issue_for_user,
        args: [:user_id],
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
        ]

      define :rotate_session,
        action: :rotate,
        args: [:refresh_token],
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
        ]
    end

    resource Kiddo.Accounts.Auth.AccessToken

    resource Kiddo.Accounts.Auth.RefreshToken do
      define :find_refresh_token_by_token,
        action: :get_by_token,
        args: [:token],
        not_found_error?: false,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
        ]
    end

    resource Kiddo.Accounts.User do
      define :find_or_create_user_from_identity,
        action: :find_or_create_from_identity,
        args: [:provider, :user_info],
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]
    end

    resource Kiddo.Accounts.Auth.ApiKey
    resource Kiddo.Accounts.Profile

    resource Kiddo.Accounts.Auth.Verification do
      define :create_verification,
        action: :create,
        args: [:type, :recipient, :expires_at],
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :get_verification_by_id,
        action: :get_by_id,
        args: [:id],
        get?: true,
        not_found_error?: false,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :set_verification_metadata,
        action: :set_metadata,
        args: [:metadata],
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :record_verification_failed_attempt,
        action: :record_failed_attempt,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :mark_verification_failed,
        action: :mark_failed,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :mark_verification_verified,
        action: :mark_verified,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :mark_verification_expired,
        action: :mark_expired,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]

      define :destroy_verification,
        action: :destroy,
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]
    end

    resource Kiddo.Accounts.Auth.UserIdentity do
      define :find_user_identity_by_strategy_and_uid,
        action: :find_by_strategy_and_uid,
        args: [:strategy, :uid],
        default_options: [
          authorize?: false,
          context: %{private: %{ash_authentication?: true}}
        ]
    end
  end
end
