# Changelog

## v0.1.0 (unreleased)

First release.

- `LiveReverseHooks.Params`: binds URL params to assigns, with `build/3`,
  `build_to/3` and `put_uri/2`; `build/3` keeps the params of the other
  hooks.
- Assign keys, query params and events can't be used twice, across the
  hooks. `LiveReverseHooks.Names` lets a hook of your own claim its names.
- `LiveReverseHooks.Hook`: functions for writing a hook, `validate!/3` for
  its options, `mount/2` and `unmount/2` for its names, `assign!/3` and
  `assigns!/3` for the assigns it reads, `state/3`, `put_state/3` and
  `delete_state/2` for the state it keeps in the socket. `use
  LiveReverseHooks.Hook, names: names` defines the `mount/4` and
  `unmount/2` of a hook with fixed names.
- The kinds of a name are `:assign`, `:param`, `:event`, `:stream`,
  `:upload` and `:state`; another kind raises. A state id is a name:
  `put_state/3` raises on an id that is not claimed.
- `LiveReverseHooks.Search`: binds a search text to a URL param and a form
  event, with `get_search/2`, `search?/2` and `build_params/2`; a new
  search drops the `:drop_params_on_change` params, and a module that
  uses it can override the `handle_search_change/3` callback.
- `LiveReverseHooks.Pagination`: binds the current page to a URL param, with
  `get_page/2`, `get_page_size/2`, `get_offset/3`, `get_limit/3`,
  `get_page_count/3`, `page_to/3`, `page_rel_to/3` and `page_size_to/3`;
  several can be mounted, the page size can come from a URL param, and an
  event patches to a page, a relative page or a size.
