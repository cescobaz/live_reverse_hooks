defmodule DemoWeb.Words.WordResetHook do
  @moduledoc """
  Resets the words of the user of the `:user_key` assign to the preset
  ones on the reset event; the `Demo.Words` events reload the list (see
  `DemoWeb.Words.WordsHook`).

      on_mount DemoWeb.Words.WordResetHook

      <button phx-click="reset">Reset words</button>

  ## Options

    * `:user_key` - the assign with the user id. Defaults to `:user_id`.
    * `:event` - the event. Defaults to `"reset"`.
  """
  use LiveReverse
  alias Demo.Words
  alias LiveReverseHooks.Hook

  @defaults [user_key: :user_id, event: "reset"]

  @impl true
  def mount(arg, _params, _session, socket) do
    {:cont, Hook.mount(socket, names(opts(arg)))}
  end

  @impl true
  def unmount(arg, socket), do: Hook.unmount(socket, names(opts(arg)))

  @impl true
  def handle_event(arg, event, _payload, socket) do
    opts = opts(arg)

    if event == opts.event do
      :ok = Words.reset_user(Hook.assign!(socket, opts.user_key, __MODULE__))
      {:halt, socket}
    else
      {:cont, socket}
    end
  end

  defp names(opts), do: [event: opts.event]
  defp opts(arg), do: Hook.validate!(arg, @defaults, __MODULE__)
end
