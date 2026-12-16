# exponentialcms-client (OCaml)

The OCaml client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves
at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with
its source commit and schema hash in `schema/SOURCE.json`).

On [Lwt](https://github.com/ocsigen/lwt) and [cohttp-lwt-unix](https://github.com/mirage/ocaml-cohttp) (HTTPS through
ocaml-tls with the system's CA certificates); a module with a record and its decoder for every schema;
`(value, Error.t) result` everywhere, with the RFC 9457 problem details of the API; ETags for conditional requests;
and a transport you can replace, for tests or another HTTP stack.

Nothing in `lib/models.ml`, `lib/api.ml` and `lib/contract.ml` is written by hand: `scripts/generate.sh` generates
them from the contract, and CI fails when the committed code differs from what the contract generates. The Contract
workflow takes the kernel's current contract every day, validates it as OpenAPI 3.1, regenerates the client and opens
a pull request.

## Install

```sh
opam install exponentialcms-client
```

Until the package is in opam-repository, pin a release:

```sh
opam pin add exponentialcms-client https://github.com/se7enxweb/exponentialcms-client-ocaml/releases/download/v0.0.1/exponentialcms-client-0.0.1.tar.gz
```

In a dune project: `(libraries exponentialcms-client)`. OCaml 4.14 or later; CI tests OCaml 4.14, 5.2 and 5.3.

## Use

```ocaml
module E = Exponentialcms_client
module M = E.Models

let main () =
  let open Lwt.Syntax in
  let client =
    E.create ~language:"eng-GB" ?token:(Sys.getenv_opt "EXPONENTIAL_API_KEY")
      "https://www.example.com/api/content/v1"
  in
  let* page = E.Api.list_children ~limit:10 ~sort:`Published client 2 in
  (match page with
  | Ok page ->
      List.iter
        (fun (item : M.Content.t) ->
          M.Content.(Printf.printf "%d %s (%s)\n" item.id item.name item.class_identifier);
          match E.field item "image" M.Image.of_yojson with
          | Ok (Some { M.Image.url = Some url; _ }) -> Printf.printf "  image %s\n" url
          | _ -> ())
        page.M.Content_page.items
  | Error error -> prerr_endline (E.Error.to_string error));
  let* content = E.Api.get_content client 57 in
  (match content with
  | Ok content -> print_endline content.M.Content.name
  | Error error when E.Error.not_found error -> print_endline "not there, or not readable"
  | Error error -> failwith (E.Error.to_string error));
  Lwt.return_unit

let () = Lwt_main.run (main ())
```

- Every operation of the contract is a function of `Exponentialcms_client.Api`: the optional parameters as optional
  arguments (`?limit`, `?cursor`, `?sort`, `?order`, `?lang`, `?image_aliases`, `?if_none_match` ...), the client, then
  the required parameters. Enum parameters are polymorphic variants (`` ~sort:`Published ``, `` ~order:`Desc ``).
- The `_with_meta` variant of each function gives `(value, meta)`; `Meta.t` has `etag`, `schema`
  (`X-Exponential-Schema`), `cache_tags`, `request_id`, `rate_limit_remaining` and every header.
- The client keeps the base URL, the language and image aliases every request reads unless it sets its own, the
  bearer token (a personal API key `expk_...` or an OAuth2 access token; without one the requests run as the anonymous
  user; `Client.pp` never prints it), the user agent, the timeout (30 seconds) and the transport.
- An error is `Error.t` with its `reason`: `Api problem` (the problem details: `code`, `title`, `detail`,
  `request_id`), `Not_modified` (304), `Status`, `Decode` or `Transport`, the `status`, `retry_after` and the `meta` of
  the answer. `Error.not_found`, `Error.rate_limited` and `Error.not_modified` answer the usual questions.
- The fields of a content are its JSON values keyed by the attribute identifier; `Exponentialcms_client.field` reads one
  as a type of the contract (`M.Image.of_yojson`, `M.Rich_text.of_yojson`,
  `E.Decode.list M.Content_reference.of_yojson` ...).
- Dates and times are RFC 3339 strings; enum values the client knows are constructors, and a value a newer installation
  sends is `Other value`.

### ETags

```ocaml
let* first = E.Api.get_content_with_meta client 57 in
match first with
| Ok (content, meta) -> (
    let* again = E.Api.get_content ?if_none_match:meta.E.Meta.etag client 57 in
    match again with
    | Ok fresh -> Lwt.return fresh
    | Error error when E.Error.not_modified error -> Lwt.return content
    | Error error -> Lwt.fail_with (E.Error.to_string error))
| Error error -> Lwt.fail_with (E.Error.to_string error)
```

### Tests of your own

A transport is a function from a request to a response, so a test answers without a server:

```ocaml
let transport (_ : E.Transport.request) =
  Lwt.return (Ok { E.Transport.status = 200; headers = []; body = {|{"api":1}|} })

let client = E.create ~transport "https://www.example.com/api/content/v1"
```

The example lists the content below a location, page by page:

```sh
dune exec examples/children.exe -- https://www.example.com/api/content/v1 2 eng-GB
```

Every answer carries the server's schema hash; `Meta.schema_matches` compares it with
`Exponentialcms_client.schema_hash`, the hash this client was generated from, to know when the client should be
regenerated.

HTTPS: cohttp-lwt-unix uses ocaml-tls (`tls-lwt`, a dependency of this package). When `lwt_ssl` is installed too,
set `CONDUIT_TLS=native` to keep ocaml-tls and its certificate checks.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `Models.Content.t` with its fields as JSON values. For records of your site's own classes, point the
generator at its document: `scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by
`https://www.example.com/api/openapi.json`.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Rust: [exponentialcms-client](https://crates.io/crates/exponentialcms-client) on crates.io
- Ruby: [exponentialcms-client](https://rubygems.org/gems/exponentialcms-client) on RubyGems
- Lua: [exponentialcms-client-lua](https://github.com/se7enxweb/exponentialcms-client-lua), for OpenResty, plain Lua and Neovim
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- Elixir and Erlang: [exponentialcms_client](https://hex.pm/packages/exponentialcms_client) on Hex

## Versions

The first version is 0.0.1 (`VERSION`). A version is a tag `v<version>` on `main`; a published version is never changed
or replaced. The supported OCaml (4.14) only moves up in a new version.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See
[LICENSING.md](https://github.com/se7enxweb/exponentialcms-client-ocaml/blob/main/LICENSING.md).
