defmodule LiveReverseHooks.NamesTest do
  use ExUnit.Case, async: true

  alias LiveReverseHooks.Names
  alias Phoenix.LiveView.{Lifecycle, Socket}

  defp socket, do: %Socket{private: %{lifecycle: %Lifecycle{}, live_temp: %{}}}

  test "claim!/2 marks the names as used, by kind" do
    socket = Names.claim!(socket(), assign: :cart, param: "cart", event: "add")

    assert Names.used(socket, :assign) == [:cart]
    assert Names.used(socket, :param) == ["cart"]
    assert Names.used(socket, :event) == ["add"]
  end

  test "claim!/2 raises on a used name, also of a hook of the library" do
    socket = Names.claim!(socket(), assign: :cart, event: "add")

    assert_raise ArgumentError, ~r/assign :cart is already used/, fn ->
      Names.claim!(socket, assign: :cart)
    end

    assert_raise ArgumentError, ~r/event "add" is already used/, fn ->
      Names.claim!(socket, assign: :other, event: "add")
    end

    # the same name twice in one claim
    assert_raise ArgumentError, ~r/param "p" is already used/, fn ->
      Names.claim!(socket, param: "p", param: "p")
    end

    assert_raise ArgumentError, ~r/assign :cart is already used/, fn ->
      LiveReverseHooks.Search.on_mount([key: :cart], %{}, %{}, socket)
    end
  end

  test "claim!/2 raises on an unknown kind" do
    assert_raise ArgumentError, ~r/unknown kind :events/, fn ->
      Names.claim!(socket(), events: "add")
    end
  end

  test "claim!/2 skips the nil names" do
    socket = Names.claim!(socket(), assign: :cart, event: nil)
    socket = Names.claim!(socket, assign: :other, event: nil)

    assert Names.used(socket, :event) == []
  end

  test "release/2 frees the names" do
    socket = Names.claim!(socket(), assign: :cart, event: "add")
    socket = Names.release(socket, assign: :cart, event: nil)

    assert Names.used(socket, :assign) == []
    assert Names.used(socket, :event) == ["add"]
    assert %Socket{} = Names.claim!(socket, assign: :cart)
  end
end
