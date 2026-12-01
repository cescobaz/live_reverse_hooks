defmodule LiveReverseHooks.Params do
  @moduledoc ~S"""
  Assigns URL params to the socket on every `handle_params`.

  Each binding maps an assign key to a param: `{:path, name}` for a path
  param, `{:query, name}` or just `name` for a query param, or `:uri` for
  the full URI. Empty strings are assigned as `nil`.

      on_mount {LiveReverseHooks.Params, uri: :uri, project_id: {:path, "id"}, page: "page"}

  It can be listed more than once: every entry's bindings are applied by
  one hook. Binding an assign key or a query param that is already used,
  also by another hook of this library, raises.
  `LiveReverse.detach/3` with an entry's bindings unbinds them; the hook
  goes with the last ones.

  `build/3` turns the bound assigns back into query params, e.g. to patch:

      push_patch(socket, to: ~p"/projects/#{id}?#{Params.build(socket, search: "x")}")
  """
  use LiveReverse, attach: :once
  import Phoenix.LiveView, only: [put_private: 3]
  alias LiveReverseHooks.{Hook, Names}
  alias Phoenix.LiveView.Socket

  @uri_key {__MODULE__, :uri}

  @doc """
  Returns the bound query params, read from the assigns and keyed by param
  name, along with the params of the other hooks of this library (e.g.
  `LiveReverseHooks.Pagination`), read from the URI stored by the last
  `handle_params` (see `put_uri/2`).

  `overrides` (map or keyword) is keyed by assign key and wins over the
  assigns; keys that are not bound are ignored. Path and `:uri` bindings
  are skipped and `nil` values are dropped, so `key: nil` removes a param.

  ## Options

    * `:keep_nil` - keeps the `nil` values, e.g. for `build_to/3` with
      `mode: :merge` to remove them from the URI. Defaults to `false`.
    * `:keep_others` - keeps the params of the other hooks. Defaults to
      `true`.
  """
  def build(socket, overrides \\ %{}, opts \\ []) do
    overrides = Map.new(overrides)
    bindings = Enum.concat(LiveReverse.args(socket, __MODULE__))

    params =
      for {key, binding} <- bindings, {:query, param} <- [source(binding)] do
        {param, Map.get(overrides, key, socket.assigns[key])}
      end

    params =
      if Keyword.get(opts, :keep_others, true),
        do: others(socket, bindings) ++ params,
        else: params

    if opts[:keep_nil] do
      Map.new(params)
    else
      params |> Enum.reject(fn {_param, value} -> is_nil(value) end) |> Map.new()
    end
  end

  @doc """
  Returns the path of `uri` with `query` as its query string. Params with
  a `nil` value are left out.

  With a socket, `uri` is the one stored by the last `handle_params` (see
  `put_uri/2`):

      push_patch(socket, to: Params.build_to(Params.build(socket, search: "x"), socket))

  ## Options

    * `:mode` - `:replace` drops the query of `uri`, `:merge` merges `query`
      into it, a `nil` value removing that param. Defaults to `:replace`.
  """
  def build_to(query, uri, opts \\ [])

  def build_to(query, %Socket{} = socket, opts) do
    case socket.private[@uri_key] do
      nil -> raise ArgumentError, "no URI stored in the socket, see put_uri/2"
      uri -> build_to(query, uri, opts)
    end
  end

  def build_to(%{} = query, uri, opts) when is_binary(uri) do
    uri = URI.parse(uri)

    query =
      case {Keyword.get(opts, :mode, :replace), uri.query} do
        {:merge, current} when is_binary(current) -> URI.decode_query(current) |> Map.merge(query)
        {mode, _current} when mode in [:merge, :replace] -> query
      end
      |> Enum.reject(fn {_param, value} -> is_nil(value) end)

    case query do
      [] -> uri.path
      query -> uri.path <> "?" <> URI.encode_query(query)
    end
  end

  @doc """
  Stores `uri` in the socket for `build_to/3`. The hook calls it on every
  `handle_params`; other hooks can too.
  """
  def put_uri(socket, uri), do: put_private(socket, @uri_key, uri)

  @impl true
  def mount(bindings, _params, _session, socket) do
    validate!(bindings)

    socket =
      socket
      |> Hook.mount(names(bindings))
      |> assign_defaults(bindings)

    {:cont, socket}
  end

  @impl true
  def unmount(bindings, socket), do: Hook.unmount(socket, names(bindings))

  @impl true
  def handle_params(groups, params, uri, socket) do
    socket =
      for bindings <- groups, binding <- bindings, reduce: put_uri(socket, uri) do
        socket ->
          case binding do
            {key, :uri} -> assign(socket, key, uri)
            {key, binding} -> assign(socket, key, param_value(params, source(binding)))
          end
      end

    {:cont, socket}
  end

  defp names(bindings) do
    for {key, binding} <- bindings,
        name <- [{:assign, key} | for({:query, param} <- [source(binding)], do: {:param, param})],
        do: name
  end

  # the params of the other hooks in the stored URI
  defp others(socket, bindings) do
    case socket.private[@uri_key] do
      nil ->
        []

      uri ->
        own = for {_key, binding} <- bindings, {:query, param} <- [source(binding)], do: param
        query = URI.decode_query(URI.parse(uri).query || "")
        Map.to_list(Map.take(query, Names.used(socket, :param) -- own))
    end
  end

  defp assign_defaults(socket, bindings) do
    Enum.reduce(bindings, socket, fn {key, _}, socket ->
      assign_new(socket, key, fn -> nil end)
    end)
  end

  defp validate!(bindings) do
    unless Keyword.keyword?(bindings) and bindings != [] do
      raise ArgumentError,
            "expected a non-empty keyword list of param bindings, got: #{inspect(bindings)}"
    end

    for {key, binding} <- bindings, source(binding) == :error do
      raise ArgumentError,
            "bad param binding #{inspect({key, binding})}, " <>
              "expected a param name, {:path | :query, name} or :uri"
    end
  end

  defp source(:uri), do: :uri
  defp source(name) when is_binary(name), do: {:query, name}

  defp source({source, name}) when source in [:path, :query] and is_binary(name),
    do: {source, name}

  defp source(_binding), do: :error

  defp param_value(params, {_source, name}), do: blank_to_nil(Map.get(params, name))

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value
end
