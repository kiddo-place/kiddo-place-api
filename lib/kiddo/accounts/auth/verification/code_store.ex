defmodule Kiddo.Accounts.Auth.Verification.CodeStore do
  @moduledoc """
  Stores temporary verification codes for local development.
  """

  require Logger
  use GenServer

  alias Kiddo.Accounts.Auth.Verification

  @name __MODULE__

  def start_link(_opts), do: GenServer.start_link(__MODULE__, %{}, name: @name)

  @spec request_code(Verification.t()) :: {:ok, nil}
  def request_code(%Verification{} = verification) do
    code = generate_code()
    :ok = put(verification.id, code, verification.expires_at)

    Logger.info("Verification code for #{verification.recipient}: #{code}")
    {:ok, nil}
  end

  @spec put(String.t(), String.t(), DateTime.t()) :: :ok
  def put(verification_id, code, expires_at) do
    GenServer.call(@name, {:put, verification_id, code, expires_at})
  end

  @spec verify(String.t(), String.t()) :: :ok | {:error, :invalid_code}
  def verify(verification_id, code) do
    GenServer.call(@name, {:verify, verification_id, code})
  end

  @spec current_code(String.t()) :: {:ok, String.t()} | :error
  def current_code(verification_id) do
    GenServer.call(@name, {:current_code, verification_id})
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:put, verification_id, code, expires_at}, _from, state) do
    entry = %{code: code, expires_at: expires_at}
    {:reply, :ok, Map.put(state, verification_id, entry)}
  end

  @impl true
  def handle_call({:verify, verification_id, code}, _from, state) do
    case Map.get(state, verification_id) do
      %{code: stored_code, expires_at: expires_at} = entry ->
        cond do
          DateTime.compare(DateTime.utc_now(), expires_at) != :lt ->
            {:reply, {:error, :invalid_code}, Map.delete(state, verification_id)}

          Plug.Crypto.secure_compare(stored_code, code) ->
            {:reply, :ok, Map.delete(state, verification_id)}

          true ->
            {:reply, {:error, :invalid_code}, Map.put(state, verification_id, entry)}
        end

      nil ->
        {:reply, {:error, :invalid_code}, state}
    end
  end

  @impl true
  def handle_call({:current_code, verification_id}, _from, state) do
    case Map.get(state, verification_id) do
      %{code: code, expires_at: expires_at} ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:reply, {:ok, code}, state}
        else
          {:reply, :error, Map.delete(state, verification_id)}
        end

      _ ->
        {:reply, :error, Map.delete(state, verification_id)}
    end
  end

  defp generate_code do
    :crypto.strong_rand_bytes(4)
    |> :binary.decode_unsigned()
    |> rem(1_000_000)
    |> Integer.to_string()
    |> String.pad_leading(6, "0")
  end
end
