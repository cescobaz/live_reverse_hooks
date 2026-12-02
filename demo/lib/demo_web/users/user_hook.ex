defmodule DemoWeb.Users.UserHook do
  @moduledoc """
  Assigns the user id of the session, put there by the router (see
  `DemoWeb.Router`). Mount it first, so the other hooks find it.

      on_mount DemoWeb.Users.UserHook

  ## Options

    * `:key` - the assign with the user id. Defaults to `:user_id`.
    * `:session_key` - the session key with the user id. Defaults to
      `"user_id"`.
  """
  use LiveReverse
  alias LiveReverseHooks.Hook

  @defaults [key: :user_id, session_key: "user_id"]

  @impl true
  def mount(arg, _params, session, socket) do
    opts = opts(arg)
    user_id = Map.fetch!(session, opts.session_key)
    {:cont, socket |> Hook.mount(names(opts)) |> assign(opts.key, user_id)}
  end

  @impl true
  def unmount(arg, socket), do: Hook.unmount(socket, names(opts(arg)))

  defp names(opts), do: [assign: opts.key]

  defp opts(arg), do: Hook.validate!(arg, @defaults, __MODULE__)
end
