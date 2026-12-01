defmodule LiveReverseHooks.Hook do
  @moduledoc """
  Functions for writing a hook: its options, its names, the assigns it
  reads and the state it keeps in the socket.

      defmodule MyAppWeb.CartHook do
        use LiveReverse

        alias LiveReverseHooks.Hook

        @defaults [key: :cart, user_key: :required]

        @impl true
        def mount(arg, _params, _session, socket) do
          opts = Hook.validate!(arg, @defaults, __MODULE__)
          {:cont, socket |> Hook.mount(names(opts)) |> assign(opts.key, nil)}
        end

        @impl true
        def unmount(arg, socket),
          do: Hook.unmount(socket, names(Hook.validate!(arg, @defaults, __MODULE__)))

        @impl true
        def handle_params(arg, _params, _uri, socket) do
          opts = Hook.validate!(arg, @defaults, __MODULE__)
          user = Hook.assign!(socket, opts.user_key, __MODULE__)
          socket = Hook.put_state(socket, {__MODULE__, opts.key}, user.id)
          {:cont, assign(socket, opts.key, Carts.get(user))}
        end

        defp names(opts),
          do: [assign: opts.key, event: "add_to_cart", state: {__MODULE__, opts.key}]
      end

  `hook` is the module of the hook: it is named in the error messages.

  ## A hook with fixed names

  `use LiveReverseHooks.Hook, names: names`, after `use LiveReverse`,
  defines the `mount/4` that claims `names` with `mount/2` and the
  `unmount/2` that releases them with `unmount/2`. Both can be overridden.

      LiveReverse.inline MakeQuery do
        use LiveReverseHooks.Hook, names: [assign: :query]

        @impl true
        def handle_params(_arg, params, _uri, socket),
          do: {:cont, assign(socket, :query, params["q"])}
      end
  """

  import Phoenix.LiveView, only: [put_private: 3]

  alias LiveReverseHooks.Names

  defmacro __using__(opts) do
    names =
      case Keyword.pop(opts, :names) do
        {nil, _opts} ->
          raise ArgumentError, "use LiveReverseHooks.Hook needs the :names option"

        {names, []} ->
          names

        {_names, unknown} ->
          raise ArgumentError, "unknown options #{inspect(Keyword.keys(unknown))}"
      end

    quote do
      @impl LiveReverse
      def mount(_arg, _params, _session, socket),
        do: {:cont, LiveReverseHooks.Hook.mount(socket, unquote(names))}

      @impl LiveReverse
      def unmount(_arg, socket), do: LiveReverseHooks.Hook.unmount(socket, unquote(names))

      defoverridable mount: 4, unmount: 2
    end
  end

  @doc """
  Returns the options of a hook as a map: `arg` (the `on_mount` argument,
  a keyword list or `:default` for none) over `defaults`.

  `defaults` is a keyword list of option to default. The default
  `:required` marks an option with no default, so `:required` can't be
  the default value of an option.

  Raises `ArgumentError` on an option missing from `defaults` and on a
  required option missing from `arg`.

      Hook.validate!([key: :items], [key: :required, limit: 20], MyHook)
      #=> %{key: :items, limit: 20}
  """
  def validate!(:default, defaults, hook), do: validate!([], defaults, hook)

  def validate!(arg, defaults, hook) when is_list(arg) do
    case Keyword.keys(arg) -- Keyword.keys(defaults) do
      [] -> :ok
      unknown -> raise ArgumentError, "unknown #{inspect(hook)} options #{inspect(unknown)}"
    end

    Map.new(defaults, fn {key, default} ->
      case {Keyword.fetch(arg, key), default} do
        {{:ok, value}, _default} ->
          {key, value}

        {:error, :required} ->
          raise ArgumentError, "#{inspect(hook)} needs the #{inspect(key)} option"

        {:error, default} ->
          {key, default}
      end
    end)
  end

  @doc """
  Claims `names`, the names of a hook, as `LiveReverseHooks.Names.claim!/2`
  does: it raises `ArgumentError` when another hook uses one of them.

  A `{:state, id}` name is an id of `put_state/3`.

      Hook.mount(socket, assign: :cart, event: "add_to_cart", state: {MyHook, :cart})
  """
  def mount(socket, names), do: Names.claim!(socket, names)

  @doc """
  Releases `names`, claimed by `mount/2`, and deletes the state of its
  `{:state, id}` names.
  """
  def unmount(socket, names) do
    socket = for {:state, id} <- names, id != nil, reduce: socket, do: (s -> delete_state(s, id))
    Names.release(socket, names)
  end

  @doc """
  Returns the assign `key`. Raises `ArgumentError` when it is missing.
  """
  def assign!(socket, key, hook) do
    case socket.assigns do
      %{^key => value} ->
        value

      _missing ->
        raise ArgumentError,
              "#{inspect(hook)} needs the #{inspect(key)} assign: " <>
                "mount the hook that sets it above this one"
    end
  end

  @doc """
  Returns a map with the values of the assigns of `mapping`, a keyword
  list of key to assign key. Raises `ArgumentError` when an assign is
  missing.

      Hook.assigns!(socket, [id: :user_id], MyHook)
      #=> %{id: 7}
  """
  def assigns!(socket, mapping, hook),
    do: Map.new(mapping, fn {key, assign} -> {key, assign!(socket, assign, hook)} end)

  @doc """
  Returns the state stored as `id` with `put_state/3`, or `default`.
  """
  def state(socket, id, default \\ nil), do: Map.get(socket.private, private_key(id), default)

  @doc """
  Stores `state` in the socket as `id`, any term. It is not an assign:
  it is not rendered and a change of it is not tracked.

  Raises `ArgumentError` when `{:state, id}` is not a claimed name, see
  `mount/2`.
  """
  def put_state(socket, id, state) do
    unless id in Names.used(socket, :state) do
      raise ArgumentError,
            "state #{inspect(id)} is not claimed: pass state: #{inspect(id)} to Hook.mount/2"
    end

    put_private(socket, private_key(id), state)
  end

  @doc """
  Removes the state stored as `id`.
  """
  def delete_state(socket, id),
    do: %{socket | private: Map.delete(socket.private, private_key(id))}

  defp private_key(id), do: {__MODULE__, id}
end
