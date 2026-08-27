defmodule Kiddo.Accounts.Auth.VerificationTest do
  use Kiddo.DataCase, async: false

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.Verification

  describe "read :read" do
    test "returns verifications" do
      verification = generate(verification())

      assert {:ok, [%Verification{id: verification_id, status: :pending}]} =
               Verification
               |> Ash.Query.for_read(:read, %{}, authorize?: false)
               |> Ash.read()

      assert verification_id == verification.id
    end
  end

  describe "read :get_by_id" do
    test "returns a verification by id" do
      verification = generate(verification())

      assert {:ok, [%Verification{id: verification_id, recipient: recipient}]} =
               Verification
               |> Ash.Query.for_read(:get_by_id, %{id: verification.id}, authorize?: false)
               |> Ash.read()

      assert verification_id == verification.id
      assert recipient == verification.recipient
    end
  end

  describe "create :create" do
    test "creates a pending verification" do
      expires_at = DateTime.add(DateTime.utc_now(), 600, :second)

      assert {:ok,
              %Verification{
                type: :sms_test,
                recipient: "+491234567890",
                status: :pending,
                attempts: 0,
                expires_at: ^expires_at
              }} =
               Ash.create(
                 Verification,
                 %{type: :sms_test, recipient: "+491234567890", expires_at: expires_at},
                 action: :create,
                 authorize?: false,
                 context: %{ip_address: Ecto.UUID.generate()}
               )
    end
  end

  describe "update :set_metadata" do
    test "sets metadata on a pending verification" do
      verification = generate(verification())

      assert {:ok, %Verification{metadata: %{"provider_reference" => "provider-reference"}}} =
               Ash.update(
                 verification,
                 %{metadata: %{"provider_reference" => "provider-reference"}},
                 action: :set_metadata,
                 authorize?: false
               )
    end
  end

  describe "update :mark_verified" do
    test "marks a pending verification as verified" do
      verification = generate(verification())

      assert {:ok, %Verification{status: :verified, verified_at: %DateTime{}}} =
               Ash.update(verification, %{}, action: :mark_verified, authorize?: false)
    end
  end

  describe "update :record_verification_failed_attempt" do
    test "records a failed attempt" do
      verification = generate(verification())

      assert {:ok, %Verification{status: :pending, attempts: 1}} =
               Ash.update(verification, %{}, action: :record_failed_attempt, authorize?: false)
    end
  end

  describe "update :mark_failed" do
    test "marks a verification as failed after ten attempts" do
      verification = generate(verification(attempts: 10))

      assert {:ok, %Verification{status: :failed, attempts: 10}} =
               Ash.update(verification, %{}, action: :mark_failed, authorize?: false)
    end
  end

  describe "update :mark_expired" do
    test "marks an expired verification as expired" do
      verification =
        generate(verification(expires_at: DateTime.add(DateTime.utc_now(), -1, :second)))

      assert {:ok, %Verification{status: :expired}} =
               Ash.update(verification, %{}, action: :mark_expired, authorize?: false)
    end
  end

  describe "destroy :destroy" do
    test "destroys a verification" do
      verification = generate(verification())

      assert :ok = Ash.destroy(verification, action: :destroy, authorize?: false)

      assert {:ok, nil} =
               Ash.get(Verification, verification.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end
end
