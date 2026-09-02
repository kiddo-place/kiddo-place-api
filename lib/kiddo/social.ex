defmodule Kiddo.Social do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    error_handler {Kiddo.JsonApiErrorHandler, :handle_error, []}

    routes do
      base_route "/invite_codes", Kiddo.Social.FriendCode do
        route :post, "/validate", :validate
      end

      base_route "/friend_requests", Kiddo.Social.FriendRequest do
        index :read
        get :read
        post :send

        # i don't like these RPC-style endpoints that much, i think it would be
        # more RESTful to have something like a FriendRequestResponse resource.
        # However, that adds more complexity for the sake of making it more
        # RESTful. Maybe i'll change my mind one day.
        patch :accept, route: "/:id/accept"
        patch :ignore, route: "/:id/ignore"
      end

      base_route "/friendships", Kiddo.Social.Friendship do
        index :read
        get :read
        delete :remove
      end

      base_route "/activities", Kiddo.Social.Activity do
        index :read
        get :read
        post :create
      end

      base_route "/activity_events", Kiddo.Social.ActivityEvent do
        post :create
      end
    end
  end

  resources do
    resource Kiddo.Social.Referral
    resource Kiddo.Social.Friendship
    resource Kiddo.Social.FriendshipEdge
    resource Kiddo.Social.FriendRequest
    resource Kiddo.Social.FriendCode
    resource Kiddo.Social.Activity
    resource Kiddo.Social.ActivityEvent
  end
end
