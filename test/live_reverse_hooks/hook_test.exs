defmodule LiveReverseHooks.HookTest do
  use ExUnit.Case, async: true

  alias LiveReverseHooks.Hook
  alias Phoenix.LiveView.{Lifecycle, Socket}

  @defaults [key: :required, limit: 20, event: nil]

  defp socket, do: %Socket{private: %{lifecycle: %Lifecycle{}, live_temp: %{}}}

  test "validate!/3 returns the options over the defaults, as a map" do
    assert Hook.validate!([key: :items], @defaults, MyHook) ==
             %{key: :items, limit: 20, event: nil}

    assert Hook.validate!([key: :items, limit: nil, event: "more"], @defaults, MyHook) ==
             %{key: :items, limit: nil, event: "more"}
  end

  test "validate!/3 takes :default as no options" do
    assert Hook.validate!(:default, [limit: 20], MyHook) == %{limit: 20}
  end

  test "validate!/3 raises on an unknown and on a missing option" do
    assert_raise ArgumentError, ~r/unknown MyHook options \[:size\]/, fn ->
      Hook.validate!([key: :items, size: 1], @defaults, MyHook)
    end

    assert_raise ArgumentError, ~r/MyHook needs the :key option/, fn ->
      Hook.validate!([limit: 1], @defaults, MyHook)
    end

    assert_raise ArgumentError, ~r/MyHook needs the :key option/, fn ->
      Hook.validate!(:default, @defaults, MyHook)
    end
  end

  test "assign!/3 returns the assign, also a nil one, and raises on a missing one" do
    socket = %{socket() | assigns: %{__changed__: %{}, user_id: 7, team_id: nil}}

    assert Hook.assign!(socket, :user_id, MyHook) == 7
    assert Hook.assign!(socket, :team_id, MyHook) == nil

    assert_raise ArgumentError, ~r/MyHook needs the :query assign/, fn ->
      Hook.assign!(socket, :query, MyHook)
    end
  end

  test "assigns!/3 maps keys to the values of the assigns" do
    socket = %{socket() | assigns: %{__changed__: %{}, user_id: 7, team_id: 3}}

    assert Hook.assigns!(socket, [id: :user_id, team: :team_id], MyHook) == %{id: 7, team: 3}
    assert Hook.assigns!(socket, [], MyHook) == %{}

    assert_raise ArgumentError, ~r/MyHook needs the :query assign/, fn ->
      Hook.assigns!(socket, [id: :user_id, query: :query], MyHook)
    end
  end

  test "the state is kept by id" do
    socket = socket() |> Hook.put_state({MyHook, :a}, 1) |> Hook.put_state({MyHook, :b}, 2)

    assert Hook.state(socket, {MyHook, :a}) == 1
    assert Hook.state(socket, {MyHook, :b}) == 2
    assert Hook.state(socket, {MyHook, :c}) == nil
    assert Hook.state(socket, {MyHook, :c}, :none) == :none
  end

  test "the state does not touch the private keys of the socket" do
    socket = Hook.put_state(socket(), :lifecycle, :mine)

    assert %Lifecycle{} = socket.private.lifecycle
    assert Hook.state(socket, :lifecycle) == :mine
  end

  test "delete_state/2 removes the state" do
    socket = socket() |> Hook.put_state(MyHook, 1) |> Hook.delete_state(MyHook)

    assert Hook.state(socket, MyHook) == nil
    assert socket.private == socket().private
    assert Hook.delete_state(socket, MyHook) == socket
  end
end
