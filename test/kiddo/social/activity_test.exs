defmodule Kiddo.Places.ActivityTest do
  use Kiddo.DataCase, async: true
  use AshOban.Test, repo: Kiddo.Repo

  import Kiddo.Generator

  alias Kiddo.Places.{PlaceSnapshot, Address}
  alias Kiddo.Social.{Activity, ActivityEvent}
  alias Kiddo.Events.Event

  describe "create :create" do
    test "creates an activity with an existing place" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())

      # prepare case where user already has a previous activity but it is ended
      _existing_activity = generate(activity(user, status: :ended))

      assert {:ok, activity} =
               Ash.create(
                 Activity,
                 %{
                   place_id: place.id,
                   note: "Hello",
                   kids: ["Robin"]
                 },
                 action: :create,
                 actor: user
               )

      assert activity.place_id == place.id
      assert activity.author_id == user.id

      assert activity.place_snapshot == %PlaceSnapshot{
               id: place.id,
               name: place.name,
               address: place.address,
               latitude: place.latitude,
               longitude: place.longitude,
               source: place.source,
               attribution: place.attribution
             }

      assert activity.note == "Hello"
      assert activity.kids == ["Robin"]
      assert activity.status == :active
      assert activity.ended_at == nil
      assert %DateTime{} = activity.created_at
      assert %DateTime{} = activity.updated_at
    end

    test "creates an activity with a new place" do
      user = generate(user())
      _profile = generate(profile(user))

      assert {:ok, activity} =
               Ash.create(
                 Activity,
                 %{
                   new_place: %{
                     name: "Trude-Herr-Park",
                     address: %Address{
                       street: "Zwirnerstraße",
                       street_number: "16",
                       postal_code: "50678",
                       city: "Köln",
                       country: "Germany"
                     },
                     latitude: 50.9251,
                     longitude: 6.9631
                   },
                   note: "Hello",
                   kids: ["Robin"]
                 },
                 action: :create,
                 actor: user
               )

      assert activity.place_id != nil

      assert activity.place_snapshot == %PlaceSnapshot{
               id: activity.place_id,
               name: "Trude-Herr-Park",
               address: %Address{
                 street: "Zwirnerstraße",
                 street_number: "16",
                 postal_code: "50678",
                 city: "Köln",
                 country: "Germany",
                 region: nil
               },
               attribution: "",
               latitude: 50.9251,
               longitude: 6.9631
             }
    end

    test "cannot create an activity with both a new and existing place" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.InvalidChanges{fields: [:place_id, :new_place]}]
              }} =
               Ash.create(
                 Activity,
                 %{
                   place_id: place.id,
                   new_place: %{
                     name: "Trude-Herr-Park",
                     address: %Address{
                       street: "Zwirnerstraße",
                       street_number: "16",
                       postal_code: "50678",
                       city: "Köln",
                       country: "Germany"
                     },
                     latitude: 50.9251,
                     longitude: 6.9631
                   },
                   note: "Hello",
                   kids: ["Robin"]
                 },
                 action: :create,
                 actor: user
               )
    end

    test "cannot create an activity when there is already an active activity for the user" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      _existing_activity = generate(activity(user, status: :active))

      assert {:error,
              %Ash.Error.Invalid{
                errors: [
                  %Ash.Error.Changes.InvalidAttribute{message: "already has an active activity"}
                ]
              }} =
               Ash.create(
                 Activity,
                 %{
                   place_id: place.id,
                   note: "Hello",
                   kids: ["Robin"]
                 },
                 action: :create,
                 actor: user
               )
    end

    test "requires an actor with a profile" do
      user = generate(user())
      place = generate(place())

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.create(
                 Activity,
                 %{
                   place_id: place.id,
                   note: "Hello",
                   kids: ["Robin"]
                 },
                 action: :create,
                 actor: user
               )
    end

    test "records an activity.created event" do
      user = generate(user())
      generate(profile(user))
      place = generate(place())
      user_id = user.id
      place_id = place.id

      assert {:ok, activity} =
               Ash.create(
                 Activity,
                 %{place_id: place.id, note: "Hi", kids: ["Charlie"]},
                 action: :create,
                 actor: user
               )

      activity_id = activity.id

      assert {:ok,
              [
                %Event{
                  type: "activity.created",
                  aggregate_id: ^activity_id,
                  dedupe_key: "activity.created:" <> ^activity_id,
                  actor_id: ^user_id,
                  payload:
                    %{
                      "author_id" => ^user_id,
                      "place_id" => ^place_id,
                      "activity_id" => ^activity_id,
                      "note" => "Hi",
                      "kids" => ["Charlie"]
                    } = payload
                }
              ]} = Ash.read(Event)

      assert payload["place_snapshot"] == Jason.decode!(Jason.encode!(activity.place_snapshot))
    end
  end

  describe "read :read" do
    test "returns the user's activities" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      created_activity = generate(activity(user, place_id: place.id))

      assert {:ok, [activity]} = Ash.read(Activity, actor: user)
      assert activity.id == created_activity.id
    end

    test "only lists the actor's activities" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())
      _profile_b = generate(profile(user_b))
      place = generate(place())
      _user_a_activity = generate(activity(user_a, place_id: place.id))

      assert {:ok, []} = Ash.read(Activity, actor: user_b)
    end

    test "cannot read any user's activity" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())
      _profile_b = generate(profile(user_b))
      place = generate(place())
      user_a_activity = generate(activity(user_a, place_id: place.id))

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.get(Activity, user_a_activity.id, actor: user_b)
    end

    test "returns a friend's activity" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())
      _profile_b = generate(profile(user_b))
      place = generate(place())
      user_a_activity = generate(activity(user_a, place_id: place.id))
      _friendship = generate(friendship(user_a, user_b))

      assert {:ok, [activity]} = Ash.read(Activity, actor: user_b)
      assert activity.id == user_a_activity.id
    end
  end

  describe "update :update" do
    test "updates an activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:ok, updated_activity} =
               Ash.update(activity, %{note: "Aloha", kids: ["Lilo", "Stitch"]},
                 action: :update,
                 actor: user
               )

      assert updated_activity.note == "Aloha"
      assert updated_activity.kids == ["Lilo", "Stitch"]
    end

    test "cannot update another user's activity" do
      user = generate(user())
      user_b = generate(user())
      _profile = generate(profile(user))
      _profile_b = generate(profile(user_b))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(activity, %{note: "Aloha", kids: ["Lilo", "Stitch"]},
                 action: :update,
                 actor: user_b
               )
    end

    test "cannot update a friend's activity" do
      user_a = generate(user())
      user_b = generate(user())
      _profile_a = generate(profile(user_a))
      _profile_b = generate(profile(user_b))
      place = generate(place())
      activity = generate(activity(user_a, place_id: place.id))
      _friendship = generate(friendship(user_a, user_b))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(activity, %{note: "Aloha", kids: ["Lilo", "Stitch"]},
                 action: :update,
                 actor: user_b
               )
    end
  end

  describe "update :end" do
    test "sets an activity to ended" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:ok, updated_activity} =
               Ash.update(activity, %{},
                 action: :end,
                 actor: user
               )

      assert updated_activity.status == :ended
      assert %DateTime{} = updated_activity.ended_at
    end

    test "cannot end another user's activity" do
      user = generate(user())
      user_b = generate(user())
      _profile = generate(profile(user))
      _profile_b = generate(profile(user_b))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(activity, %{},
                 action: :end,
                 actor: user_b
               )
    end

    test "cannot end a friend's activity" do
      user_a = generate(user())
      user_b = generate(user())
      _profile_a = generate(profile(user_a))
      _profile_b = generate(profile(user_b))
      place = generate(place())
      activity = generate(activity(user_a, place_id: place.id))
      _friendship = generate(friendship(user_a, user_b))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(activity, %{},
                 action: :end,
                 actor: user_b
               )
    end
  end

  describe "destroy :destroy" do
    test "destroys an activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      assert :ok = Ash.destroy(activity, action: :destroy)

      assert {:ok, nil} =
               Ash.get(Activity, activity.id, authorize?: false, not_found_error?: false)
    end

    test "cascade deletes all related activity events" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      event_1 = generate(activity_event(activity_id: activity.id, author_id: user.id))
      event_2 = generate(activity_event(activity_id: activity.id, author_id: user.id))

      assert :ok = Ash.destroy(activity, action: :destroy)

      assert {:ok, nil} =
               Ash.get(ActivityEvent, event_1.id, authorize?: false, not_found_error?: false)

      assert {:ok, nil} =
               Ash.get(ActivityEvent, event_2.id, authorize?: false, not_found_error?: false)
    end
  end

  describe "update :process_stale" do
    test "creates a system_ended activity event" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id, status: :active))
      activity_id = activity.id

      assert {:ok, _} = Ash.update(activity, %{}, action: :process_stale)

      assert {:ok, [%ActivityEvent{activity_id: ^activity_id, kind: :system_ended}]} =
               Ash.read(ActivityEvent, authorize?: false)
    end

    test "runs for activities that are active for too long" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())

      activity =
        generate(
          activity(user,
            place_id: place.id,
            status: :active,
            created_at: DateTime.add(DateTime.utc_now(), -4, :hour)
          )
        )

      assert assert_would_schedule(activity, :process_stale)

      # 2 successful, one for trigger and one fot the actual job
      assert %{success: 2, failure: 0, discard: 0} =
               schedule_and_run_triggers({Activity, :process_stale})

      updated_activity = Ash.reload!(activity, authorize?: false)
      assert updated_activity.status == :ended
    end
  end
end
