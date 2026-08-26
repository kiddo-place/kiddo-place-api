defmodule Kiddo.Accounts.Auth.SMS.CodeStore do
  @moduledoc """
  Stores temporary codes only for development server sms codes.
  """

  use GenServer

  @name __MODULE__

  def start_link(_opts), do: GenServer.start_link(__MODULE__, %{}, name: @name)

  def put(phone_number, code, lifetime_seconds) do
    GenServer.call(@name, {:put, phone_number, code, lifetime_seconds})
  end

  def verify(phone_number, code) do
    GenServer.call(@name, {:verify, phone_number, code})
  end

  def current_code(phone_number) do
    GenServer.call(@name, {:current_code, phone_number})
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:put, phone_number, code, lifetime_seconds}, _from, state) do
    expires_at = DateTime.add(DateTime.utc_now(), lifetime_seconds, :second)
    {:reply, :ok, Map.put(state, phone_number, %{code: code, expires_at: expires_at})}
  end

  @impl true
  def handle_call({:verify, phone_number, code}, _from, state) do
    case Map.get(state, phone_number) do
      %{code: stored_code, expires_at: expires_at} = entry ->
        cond do
          DateTime.compare(DateTime.utc_now(), expires_at) == :gt ->
            {:reply, {:error, :invalid_code}, Map.delete(state, phone_number)}

          Plug.Crypto.secure_compare(stored_code, code) ->
            {:reply, :ok, Map.delete(state, phone_number)}

          true ->
            {:reply, {:error, :invalid_code}, Map.put(state, phone_number, entry)}
        end

      nil ->
        {:reply, {:error, :invalid_code}, state}
    end
  end

  @impl true
  def handle_call({:current_code, phone_number}, _from, state) do
    case Map.get(state, phone_number) do
      %{code: code, expires_at: expires_at} ->
        if DateTime.compare(DateTime.utc_now(), expires_at) != :gt do
          {:reply, {:ok, code}, state}
        else
          {:reply, :error, Map.delete(state, phone_number)}
        end

      _ ->
        {:reply, :error, Map.delete(state, phone_number)}
    end
  end
end
