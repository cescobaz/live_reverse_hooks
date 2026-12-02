# LiveReverseHooks

Ready-made [LiveReverse](https://github.com/cescobaz/live_reverse) hooks for
Phoenix LiveView. Plug them in with `on_mount`.

## Hooks

Each hook runs before the LiveView's own callbacks, so in `handle_params/3`
the assigns are already set from the URL. All hooks of this library share
the URL: a patch from one keeps the params of the others, and binding the
same assign, param or event twice raises.

### Search

`LiveReverseHooks.Search` binds a search text to a URL param and a form
event.

- Set the param to listen to (default `"search"`), it lands in the
  `:search` assign.
- Set the event to listen to (default `"search"`), it changes the param
  for you.
- Attach a `<form phx-change="search">` to the view, the job is done.
- Set the params to drop on a new search, e.g.
  `drop_params_on_change: ["page"]` to go back to the first page.
  `use LiveReverseHooks.Search` and override `handle_search_change/3`
  to do more.
- Read it with `get_search/2` or `search?/2`.

```elixir
defmodule MyAppWeb.UserLive do
  use MyAppWeb, :live_view
  alias LiveReverseHooks.Search

  on_mount {Search, drop_params_on_change: ["page"]}

  def handle_params(_params, _uri, socket) do
    users =
      if Search.search?(socket),
        do: MyApp.Accounts.search_users(Search.get_search(socket)),
        else: MyApp.Accounts.list_users()

    {:noreply, assign(socket, :users, users)}
  end

  def render(assigns) do
    ~H"""
    <form phx-change="search" phx-submit="search">
      <input type="search" name="search" value={@search} phx-debounce="300" />
    </form>
    <ul>
      <li :for={user <- @users}>{user.name}</li>
    </ul>
    """
  end
end
```

### Pagination

`LiveReverseHooks.Pagination` binds the current page to a URL param.

- Set the param to listen to (default `"page"`), it lands in the
  `:page` assign as `%{page: 3, size: 20}`.
- Set the event to listen to (default `"page"`), it changes the param
  for you.
- Attach a `<button phx-click="page" phx-value-rel="1">` to the view,
  the job is done.
- Query with `get_offset/3` and `get_limit/3`.

```elixir
defmodule MyAppWeb.ItemLive do
  use MyAppWeb, :live_view
  alias LiveReverseHooks.Pagination

  on_mount {Pagination, page_size: 20, page_size_param: "size"}

  def handle_params(_params, _uri, socket) do
    items =
      MyApp.Items.list(
        offset: Pagination.get_offset(socket),
        limit: Pagination.get_limit(socket)
      )

    {:noreply, assign(socket, :items, items)}
  end

  def render(assigns) do
    ~H"""
    <ul>
      <li :for={item <- @items}>{item.name}</li>
    </ul>
    <button phx-click="page" phx-value-rel="-1" disabled={@page.page == 1}>Previous</button>
    <span>Page {@page.page}</span>
    <button phx-click="page" phx-value-rel="1">Next</button>
    <button phx-click="page" phx-value-size="50">50 per page</button>
    """
  end
end
```

### Params

`LiveReverseHooks.Params` assigns URL params on every `handle_params`.

- Set the params to listen to: path (`{:path, "id"}`), query (`"tab"`)
  or the full URI (`:uri`).
- Read them as assigns, anywhere: callbacks, `render/1`, components.
  Empty strings come as `nil`.
- Build a `:to` for navigation easily with `build/3` + `build_to/3`,
  without missing a query key.

```elixir
defmodule MyAppWeb.ProjectLive do
  use MyAppWeb, :live_view
  alias LiveReverseHooks.Params

  # live "/projects/:id", ProjectLive
  on_mount {Params, project_id: {:path, "id"}, tab: "tab"}

  def handle_params(_params, _uri, socket) do
    # @project_id and @tab are already assigned here.
    #
    # Yes, this is a Repo call straight from the LiveView. Somewhere a
    # senior engineer just spilled their coffee and doesn't know why.
    # Put it in a context. Do it for them.
    project = MyApp.Repo.get!(MyApp.Project, socket.assigns.project_id)

    {:noreply, assign(socket, :project, project)}
  end

  def handle_event("show_tab", %{"tab" => tab}, socket) do
    # => "/projects/42?tab=members"
    to = socket |> Params.build(tab: tab) |> Params.build_to(socket)

    {:noreply, push_patch(socket, to: to)}
  end

  def render(assigns) do
    ~H"""
    <h1>{@project.name}</h1>
    <button phx-click="show_tab" phx-value-tab="overview">Overview</button>
    <button phx-click="show_tab" phx-value-tab="members">Members</button>
    <.members :if={@tab == "members"} project={@project} />
    """
  end
end
```

See the module docs for the details.

## Write your own hook

`LiveReverseHooks.Hook` is the toolbox the hooks above are built with.
Use it to write a hook that plays well with the others.

- Read the `on_mount` options with `validate!/3`: you get a map, with
  your defaults filled in. An unknown or missing option raises.
- Claim the names your hook uses (assigns, events, state) with `mount/2`,
  give them back with `unmount/2`. A name used by another hook raises.
- Read an assign set by another hook with `assign!/3`. If it is missing,
  the error tells to mount that hook first.
- Keep private data in the socket with `put_state/3` and `state/3`. It is
  not an assign, so it is not rendered.

```elixir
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
    {:cont, assign(socket, opts.key, MyApp.Carts.get(user))}
  end

  defp names(opts), do: [assign: opts.key]
end
```

Then mount it: `on_mount {MyAppWeb.CartHook, user_key: :current_user}`.

No options, always the same names? `use LiveReverseHooks.Hook` writes
`mount` and `unmount` for you:

```elixir
LiveReverse.inline MakeQuery do
  use LiveReverseHooks.Hook, names: [assign: :query]

  @impl true
  def handle_params(_arg, params, _uri, socket),
    do: {:cont, assign(socket, :query, params["q"])}
end
```

## Installation

Add `live_reverse_hooks` to your dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:live_reverse_hooks, git: "git@github.com:cescobaz/live_reverse_hooks.git", branch: "main"}
  ]
end
```

## License

MIT, see the `LICENSE` file.
