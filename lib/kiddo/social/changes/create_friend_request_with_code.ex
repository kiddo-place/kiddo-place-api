defmodule Kiddo.Social.Changes.CreateFriendRequestWithCode do
  use Ash.Resource.Change

  alias Ash.Changeset
  alias Kiddo.Social.{FriendCode, FriendRequest, Friendship}

  @impl true
  def change(changeset, _opts, context) do
    Changeset.before_action(changeset, fn changeset ->
      with {:ok, friend_code} <- Changeset.fetch_argument(changeset, :friend_code),
           {:ok, sender_id} <- actor_id(context),
           {:ok, recipient_id} <- resolve_recipient(friend_code, context),
           :ok <- validate_not_self(sender_id, recipient_id),
           {:ok, false} <- friendship_exists?(sender_id, recipient_id, context),
           {:ok, false} <- pending_request_exists?(sender_id, recipient_id, context) do
        changeset
        |> Changeset.force_change_attribute(:sender_id, sender_id)
        |> Changeset.force_change_attribute(:recipient_id, recipient_id)
      else
        {:ok, true} -> Changeset.add_error(changeset, "users are already friends")
        {:error, error} -> Changeset.add_error(changeset, error)
      end
    end)
  end

  defp actor_id(%{actor: %{id: id}}), do: {:ok, id}
  defp actor_id(_context), do: {:error, "authentication is required"}

  defp resolve_recipient(code, context) do
    code = code |> String.trim() |> String.upcase()

    case Ash.get(FriendCode, %{code: code}, scope: context, authorize?: false) do
      {:ok, nil} -> {:error, "friend code is invalid"}
      {:ok, friend_code} -> {:ok, friend_code.owner_id}
      {:error, error} -> {:error, error}
    end
  end

  defp validate_not_self(sender_id, sender_id),
    do: {:error, "you cannot send a friend request to yourself"}

  defp validate_not_self(_sender_id, _recipient_id), do: :ok

  defp friendship_exists?(requester_id, recipient_id, context) do
    with {:ok, nil} <- find_friendship(requester_id, recipient_id, context),
         {:ok, nil} <- find_friendship(recipient_id, requester_id, context) do
      {:ok, false}
    else
      {:ok, _friendship} -> {:ok, true}
      {:error, error} -> {:error, error}
    end
  end

  defp pending_request_exists?(sender_id, recipient_id, context) do
    with {:ok, nil} <- find_pending_request(sender_id, recipient_id, context),
         {:ok, nil} <- find_pending_request(recipient_id, sender_id, context) do
      {:ok, false}
    else
      {:ok, _request} -> {:ok, true}
      {:error, error} -> {:error, error}
    end
  end

  defp find_friendship(requester_id, recipient_id, context) do
    Friendship
    |> Ash.Query.for_read(:get_by_participants, %{
      requester_id: requester_id,
      recipient_id: recipient_id
    })
    |> Ash.read_one(scope: context, authorize?: false)
  end

  defp find_pending_request(sender_id, recipient_id, context) do
    FriendRequest
    |> Ash.Query.for_read(:get_pending_by_participants, %{
      sender_id: sender_id,
      recipient_id: recipient_id
    })
    |> Ash.read_one(scope: context, authorize?: false)
  end
end
