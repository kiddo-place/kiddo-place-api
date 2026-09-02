defmodule Kiddo.Events.EventTest do
  use Kiddo.DataCase, async: true
  use AshOban.Test, repo: Kiddo.Repo

  import Kiddo.Generator

  alias Kiddo.Events.Event

  describe "create :create" do
    test "stores an event" do
      user = generate(user())
      user_id = user.id

      assert {:ok,
              %Event{
                dedupe_key: "abc",
                type: "foo.bar",
                payload: %{"foo" => "bar"},
                status: :pending,
                actor_id: ^user_id,
                aggregate_id: ^user_id
              }} =
               Ash.create(
                 Event,
                 %{
                   type: "foo.bar",
                   dedupe_key: "abc",
                   actor_id: user.id,
                   aggregate_id: user.id,
                   payload: %{foo: "bar"}
                 },
                 action: :create
               )
    end

    test "returns the existing event without overwriting it on a duplicate" do
      user = generate(user())
      event = generate(event(actor_id: user.id))
      event_type = event.type
      event_dedupe_key = event.dedupe_key

      assert {:ok, %Event{type: ^event_type, dedupe_key: ^event_dedupe_key}} =
               Ash.create(
                 Event,
                 %{
                   type: "new.type_definitely_unused",
                   dedupe_key: event_dedupe_key,
                   actor_id: nil,
                   aggregate_id: user.id,
                   payload: %{foo: "bar"}
                 },
                 action: :create
               )
    end

    test "runs the process action" do
      user = generate(user())

      assert {:ok, event} =
               Ash.create(
                 Event,
                 %{
                   type: "foo.bar",
                   dedupe_key: "abc",
                   actor_id: user.id,
                   aggregate_id: user.id,
                   payload: %{foo: "bar"}
                 },
                 action: :create
               )

      assert_would_schedule(event, :process)

      # 2 successful, one for trigger and one fot the actual job
      assert %{success: 2, failure: 0, discard: 0, cancelled: 0} =
               schedule_and_run_triggers({Event, :process})

      updated_event = Ash.reload!(event, authorize?: false)
      assert updated_event.status == :processed
    end

    test "fails with invalid event type format" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{errors: [%Ash.Error.Changes.InvalidAttribute{field: :type}]}} =
               Ash.create(
                 Event,
                 %{
                   type: "foo_bar",
                   dedupe_key: "abc",
                   actor_id: user.id,
                   aggregate_id: user.id,
                   payload: %{foo: "bar"}
                 },
                 action: :create
               )
    end
  end

  describe "update :process" do
    test "marks the event as processed" do
      user = generate(user())
      event = generate(event(actor_id: user.id))

      assert {:ok, updated_event} =
               Ash.update(event, %{}, action: :process)

      assert updated_event.status == :processed
      assert %DateTime{} = updated_event.processed_at
    end
  end

  describe "update :mark_failed" do
    test "marks the event as failed" do
      user = generate(user())
      event = generate(event(actor_id: user.id))

      assert {:ok, updated_event} =
               Ash.update(event, %{},
                 action: :mark_failed,
                 private_arguments: %{error: %{"foo" => "some error"}}
               )

      assert updated_event.status == :failed
      assert %DateTime{} = updated_event.failed_at
      assert updated_event.last_error == "%{\"foo\" => \"some error\"}"
    end
  end
end
