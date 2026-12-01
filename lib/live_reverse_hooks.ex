defmodule LiveReverseHooks do
  @moduledoc """
  Ready-made `LiveReverse` hooks for Phoenix LiveView.

    * `LiveReverseHooks.Params` - assigns URL params and builds them back.
    * `LiveReverseHooks.Search` - binds a search text to a URL param and a
      form event.
    * `LiveReverseHooks.Pagination` - binds the current page to a URL param.
    * `LiveReverseHooks.Names` - the assigns, URL params and events the
      hooks of a LiveView can't share.
    * `LiveReverseHooks.Hook` - functions for writing a hook: its options,
      its names, the assigns it reads and the state it keeps in the socket.
  """
end
