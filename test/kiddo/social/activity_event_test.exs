defmodule Kiddo.Places.ActivityEventTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.{Activity, ActivityEvent}

  describe "create :create" do
    test "creates an event for the activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:ok, activity_event} =
               Ash.create(
                 ActivityEvent,
                 %{
                   activity_id: activity.id,
                   kind: :ended
                 },
                 action: :create,
                 actor: user
               )

      assert activity_event.author_id == user.id
      assert activity_event.kind == :ended
      assert activity_event.activity_id == activity.id
      assert %DateTime{} = activity_event.created_at
      assert %DateTime{} = activity_event.updated_at
    end

    test "cannot create an event for another user's activity" do
      user = generate(user())
      user_b = generate(user())
      _profile = generate(profile(user))
      _profile_b = generate(profile(user_b))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.create(
                 ActivityEvent,
                 %{
                   activity_id: activity.id,
                   kind: :ended
                 },
                 action: :create,
                 actor: user_b
               )
    end
  end

  describe "create :create with ended event" do
    test "ends the related activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:ok, _activity_event} =
               Ash.create(
                 ActivityEvent,
                 %{
                   activity_id: activity.id,
                   kind: :ended
                 },
                 action: :create,
                 actor: user
               )

      assert {:ok, %Activity{status: :ended, ended_at: %DateTime{}}} =
               Ash.get(Activity, activity.id, authorize?: false)
    end
  end

  describe "create :system_create" do
    test "creates a system event for the activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:ok, activity_event} =
               Ash.create(
                 ActivityEvent,
                 %{
                   activity_id: activity.id,
                   kind: :system_ended
                 },
                 action: :system_create,
                 actor: nil
               )

      assert activity_event.author_id == nil
      assert activity_event.kind == :system_ended
      assert activity_event.activity_id == activity.id
      assert %DateTime{} = activity_event.created_at
      assert %DateTime{} = activity_event.updated_at
    end
  end

  describe "create :system_create with system_ended event" do
    test "ends the related activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:ok, _activity_event} =
               Ash.create(
                 ActivityEvent,
                 %{
                   activity_id: activity.id,
                   kind: :system_ended
                 },
                 action: :system_create,
                 actor: nil
               )

      assert {:ok, %Activity{status: :ended, ended_at: %DateTime{}}} =
               Ash.get(Activity, activity.id, authorize?: false)
    end
  end

  describe "destroy :destroy" do
    test "destroys an activity event" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))
      activity_event = generate(activity_event(activity_id: activity.id, author_id: user.id))

      assert :ok = Ash.destroy(activity_event, action: :destroy)

      assert {:ok, nil} =
               Ash.get(ActivityEvent, activity_event.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end

  describe "read :read" do
    test "returns the user's activity events" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))
      created_event = generate(activity_event(activity_id: activity.id, author_id: user.id))

      assert {:ok, [activity_event]} = Ash.read(ActivityEvent, actor: user)
      assert activity_event.id == created_event.id
    end

    test "only lists the actor's activity events" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())
      _profile_b = generate(profile(user_b))
      place = generate(place())
      user_a_activity = generate(activity(user_a, place_id: place.id))

      _user_a_event =
        generate(activity_event(activity_id: user_a_activity.id, author_id: user_a.id))

      assert {:ok, []} = Ash.read(Activity, actor: user_b)
    end

    test "cannot read another user's activity event" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())
      _profile_b = generate(profile(user_b))
      place = generate(place())
      user_a_activity = generate(activity(user_a, place_id: place.id))

      user_a_event =
        generate(activity_event(activity_id: user_a_activity.id, author_id: user_a.id))

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.get(ActivityEvent, user_a_event.id, actor: user_b)
    end
  end
end
