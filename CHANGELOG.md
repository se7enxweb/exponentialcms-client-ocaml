# Changelog

## Unreleased

- Updated: The client is generated from the kernel's core contract at schema `2d23bd247fa3`: `RichText` carries its
  custom tags as data (`customTags`: name, attributes, text and the tags inside).
- Added: `Api.editorial_drafts_update` writes field values into a draft; creating, updating and publishing a draft take
  `?if_match` (412 when it changed since), and publishing takes a `?body` with the expected version.
- Added: The generator knows a schema that refers to itself: `Models.Rich_text_custom_tag.t` is a recursive type with
  recursive decoder and encoder.

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json`
  (schema `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with the editorial, media and access feature sets. The scripts take
  `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and eztags
  fields carry `<field>_tags`.
- Added: `scripts/generate.py` generates every operation of the contract, GET, POST, PUT, PATCH and DELETE: a JSON request body is the record of its schema (an encoder `to_yojson` for every record and enum, a property that is not required and `None` left out), sent as `application/json`; a list parameter is a list, sent comma separated. `Transport.request` carries the method and the body.
- Added: `Exponentialcms_client.resolve` sends the address as `urlAlias` and as the deprecated `path`, so that older kernels that require `path` still answer.
- Updated: The generator reads the validation keywords, a `oneOf` of several shapes and a list of types (as `Yojson.Safe.t`), an object of typed values (as an association list, `Decode.map`), and names an inline schema whose name is taken, or a parameter enum of another operation, apart.

## 0.0.1

- Added: The OCaml client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): a module with a record and its decoder for every schema and a function for every
  operation, each with a `_with_meta` variant that gives the headers of the answer.
- Added: Requests on Lwt and cohttp-lwt-unix (HTTPS through ocaml-tls) with a client record (base URL, language, image
  aliases, bearer token or API key, user agent, timeout, transport); `(value, Error.t) result` with the RFC 9457
  problem details of the API, `Retry-After`, and 304 for `?if_none_match`.
- Added: A replaceable transport, for tests without a server and for other HTTP stacks.
- Added: The example `children`, which lists the content below a location page by page.
- Added: CI validates the contract, checks that the generated client, its formatting (ocamlformat) and the opam file
  are current, runs the tests on OCaml 4.14, 5.2 and 5.3, reads a public installation over HTTPS, runs `opam lint` and
  builds the documentation; the Contract workflow regenerates the client from the kernel's current contract and opens
  a pull request; the Release workflow publishes a tag to GitHub releases with the source tarball and the opam file for
  opam-repository.
