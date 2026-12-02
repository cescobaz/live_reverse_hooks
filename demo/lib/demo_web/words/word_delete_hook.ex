defmodule DemoWeb.Words.WordDeleteHook do
  @moduledoc """
  Deletes a word of the user of the `:user_key` assign on the delete
  event; the `Demo.Words` events reload the list (see
  `DemoWeb.Words.WordsHook`).

      on_mount DemoWeb.Words.WordDeleteHook

      <button phx-click="delete" phx-value-id={word.id}>Delete</button>

  ## Options

    * `:user_key` - the assign with the user id. Defaults to `:user_id`.
    * `:event` - the event. Defaults to `"delete"`.
    * `:event_id_path` - the event payload path with the word id, a key
      or a list of keys for a nested one. Defaults to `"id"`.
  """
  use LiveReverse
  alias Demo.Words
  alias LiveReverseHooks.Hook

  @defaults [user_key: :user_id, event: "delete", event_id_path: "id"]

  @impl true
  def mount(arg, _params, _session, socket) do
    {:cont, Hook.mount(socket, names(opts(arg)))}
  end

  @impl true
  def unmount(arg, socket), do: Hook.unmount(socket, names(opts(arg)))

  @impl true
  def handle_event(arg, event, payload, socket) do
    opts = opts(arg)

    if event == opts.event do
      with id when is_binary(id) <- get_in(payload, List.wrap(opts.event_id_path)),
           {id, ""} <- Integer.parse(id) do
        Words.delete(%{user_id: Hook.assign!(socket, opts.user_key, __MODULE__), id: id})
      end

      {:halt, socket}
    else
      {:cont, socket}
    end
  end

  defp names(opts), do: [event: opts.event]
  defp opts(arg), do: Hook.validate!(arg, @defaults, __MODULE__)
end
