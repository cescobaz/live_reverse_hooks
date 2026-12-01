defmodule LiveReverseHooks.Names do
  @moduledoc """
  The names two hooks of a LiveView can't share.

  A name is a `{kind, name}` tuple. The kinds:

    * `:assign` - an assign key
    * `:param` - a URL query param (the hooks share the URL query)
    * `:event` - an event
    * `:stream` - the name of a stream
    * `:upload` - the name of an upload
    * `:state` - an id of `LiveReverseHooks.Hook.put_state/3`

  A hook claims its names in `mount/4` and releases them in `unmount/2`:

      def mount(_arg, _params, _session, socket),
        do: {:cont, Names.claim!(socket, assign: :cart, event: "add_to_cart")}

      def unmount(_arg, socket),
        do: Names.release(socket, assign: :cart, event: "add_to_cart")

  The hooks of this library do so: claiming a name one of them uses raises.
  """

  import Phoenix.LiveView, only: [put_private: 3]

  @kinds [:assign, :param, :event, :stream, :upload, :state]

  @doc """
  Marks `names` as used, raising `ArgumentError` if one already is, or
  on an unknown kind. `nil` names are skipped.

      Names.claim!(socket, assign: :cart, param: "cart", event: nil)
  """
  def claim!(socket, names) do
    for {kind, _name} <- names, kind not in @kinds do
      raise ArgumentError, "unknown kind #{inspect(kind)}, the kinds are #{inspect(@kinds)}"
    end

    names = reject_nil(names)
    used = used(socket)

    case Enum.find(names, &(&1 in used or &1 in (names -- [&1]))) do
      nil -> put_private(socket, __MODULE__, names ++ used)
      {kind, name} -> raise ArgumentError, "#{kind} #{inspect(name)} is already used"
    end
  end

  @doc """
  Frees `names` claimed by `claim!/2`.
  """
  def release(socket, names),
    do: put_private(socket, __MODULE__, used(socket) -- reject_nil(names))

  @doc """
  Returns the used names of `kind`.
  """
  def used(socket, kind), do: for({^kind, name} <- used(socket), do: name)

  defp used(socket), do: socket.private[__MODULE__] || []

  defp reject_nil(names), do: Enum.reject(names, fn {_kind, name} -> is_nil(name) end)
end
