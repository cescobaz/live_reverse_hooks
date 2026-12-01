defmodule LiveReverseHooks.HookTest do
  use ExUnit.Case, async: true

  alias LiveReverseHooks.{Hook, Names}
  alias Phoenix.LiveView.{Lifecycle, Socket}

  @defaults [key: :required, limit: 20, event: nil]

  defmodule Fixed do
    use LiveReverse
    use LiveReverseHooks.Hook, names: [assign: :query, event: "go", state: __MODULE__]

    @impl true
    def handle_params(_arg, _params, _uri, socket),
      do: {:cont, socket |> Hook.put_state(__MODULE__, :seen) |> assign(:query, %{})}
  end

  defmodule Overridden do
    use LiveReverse
    use LiveReverseHooks.Hook, names: [assign: :cart]

    @impl true
    def mount(arg, params, session, socket) do
      {:cont, socket} = super(arg, params, session, socket)
      {:cont, assign(socket, :cart, [])}
    end
  end

  defp socket,
    do: %Socket{router: __MODULE__, private: %{lifecycle: %Lifecycle{}, live_temp: %{}}}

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

  test "use with :names defines the mount/4 and unmount/2 of the names" do
    {:cont, socket} = Fixed.on_mount(:default, %{}, %{}, socket())

    assert Names.used(socket, :assign) == [:query]
    assert Names.used(socket, :event) == ["go"]

    assert_raise ArgumentError, ~r/assign :query is already used/, fn ->
      LiveReverseHooks.Search.on_mount([key: :query], %{}, %{}, socket)
    end

    {:cont, socket} = Fixed.handle_params(:default, %{}, "http://h/", socket)
    assert Hook.state(socket, Fixed) == :seen

    socket = LiveReverse.detach(socket, Fixed)
    assert Names.used(socket, :assign) == []
    assert Hook.state(socket, Fixed) == nil
  end

  test "the mount/4 of use with :names can be overridden" do
    {:cont, socket} = Overridden.on_mount(:default, %{}, %{}, socket())

    assert socket.assigns.cart == []
    assert Names.used(socket, :assign) == [:cart]
    assert Names.used(LiveReverse.detach(socket, Overridden), :assign) == []
  end

  test "use needs :names and nothing else" do
    assert_raise ArgumentError, ~r/needs the :names option/, fn ->
      Code.eval_string("defmodule NoNames do use LiveReverseHooks.Hook end")
    end

    assert_raise ArgumentError, ~r/unknown options \[:name\]/, fn ->
      Code.eval_string("defmodule BadOption do use LiveReverseHooks.Hook, names: [], name: 1 end")
    end
  end

  test "mount/2 claims the names and unmount/2 releases them" do
    names = [assign: :cart, event: "add", stream: :items, upload: :photo, state: MyHook]
    socket = Hook.mount(socket(), names)

    assert Names.used(socket, :assign) == [:cart]
    assert Names.used(socket, :stream) == [:items]
    assert Names.used(socket, :upload) == [:photo]
    assert Names.used(socket, :state) == [MyHook]

    assert_raise ArgumentError, ~r/stream :items is already used/, fn ->
      Hook.mount(socket, stream: :items)
    end

    assert_raise ArgumentError, ~r/state MyHook is already used/, fn ->
      Hook.mount(socket, state: MyHook)
    end

    # a stream, an upload and an assign of the same name don't clash
    assert %Socket{} = Hook.mount(socket, assign: :items, upload: :items, stream: :photo)

    assert Hook.unmount(socket, names).private == socket().private |> Map.put(Names, [])
  end

  test "unmount/2 deletes the state of the state names" do
    names = [assign: :cart, state: {MyHook, :a}, state: nil]

    socket =
      socket()
      |> Hook.mount(names)
      |> Hook.mount(state: {MyHook, :b})
      |> Hook.put_state({MyHook, :a}, 1)
      |> Hook.put_state({MyHook, :b}, 2)
      |> Hook.unmount(names)

    assert Hook.state(socket, {MyHook, :a}) == nil
    assert Hook.state(socket, {MyHook, :b}) == 2
    assert Names.used(socket, :state) == [{MyHook, :b}]
  end

  test "put_state/3 raises on an id that is not claimed" do
    assert_raise ArgumentError, ~r/state MyHook is not claimed/, fn ->
      Hook.put_state(socket(), MyHook, 1)
    end

    socket = socket() |> Hook.mount(state: MyHook) |> Hook.unmount(state: MyHook)

    assert_raise ArgumentError, ~r/state MyHook is not claimed/, fn ->
      Hook.put_state(socket, MyHook, 1)
    end
  end

  test "the state is kept by id" do
    socket =
      socket()
      |> Hook.mount(state: {MyHook, :a}, state: {MyHook, :b})
      |> Hook.put_state({MyHook, :a}, 1)
      |> Hook.put_state({MyHook, :b}, 2)

    assert Hook.state(socket, {MyHook, :a}) == 1
    assert Hook.state(socket, {MyHook, :b}) == 2
    assert Hook.state(socket, {MyHook, :c}) == nil
    assert Hook.state(socket, {MyHook, :c}, :none) == :none
  end

  test "the state does not touch the private keys of the socket" do
    socket = socket() |> Hook.mount(state: :lifecycle) |> Hook.put_state(:lifecycle, :mine)

    assert %Lifecycle{} = socket.private.lifecycle
    assert Hook.state(socket, :lifecycle) == :mine
  end

  test "delete_state/2 removes the state" do
    mounted = Hook.mount(socket(), state: MyHook)
    socket = mounted |> Hook.put_state(MyHook, 1) |> Hook.delete_state(MyHook)

    assert Hook.state(socket, MyHook) == nil
    assert socket.private == mounted.private
    assert Hook.delete_state(socket, MyHook) == socket
  end
end
