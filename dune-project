(lang dune 3.0)

(name exponentialcms-client)

(generate_opam_files true)

(source
 (github se7enxweb/exponentialcms-client-ocaml))

(authors "7x (se7enx.com)" "Exponential Foundation")

(maintainers "7x <info@se7enx.com>")

(license "MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later")

(documentation "https://ocaml.org/p/exponentialcms-client/latest/doc/index.html")

(package
 (name exponentialcms-client)
 (synopsis "Client of the Exponential CMS content REST API, generated from its OpenAPI 3.1 contract")
 (description
  "The OCaml client of the Exponential content REST API (/api/content/v1), generated from the kernel's headless contract: a record and its decoder for every schema, a function for every operation on Lwt and cohttp-lwt-unix, results with the RFC 9457 problem details of the API, ETags for conditional requests and bearer token authentication.")
 (tags (exponential cms headless rest openapi client))
 (depends
  (ocaml (>= 4.14))
  (lwt (>= 5.6.0))
  (cohttp (>= 6.0.0))
  (cohttp-lwt (>= 6.0.0))
  (cohttp-lwt-unix (>= 6.0.0))
  (tls-lwt (>= 1.0.0))
  (ca-certs (>= 1.0.0))
  (mirage-crypto-rng (>= 1.1.0))
  (uri (>= 4.2.0))
  (yojson (>= 2.0.0))
  (alcotest (and :with-test (>= 1.7.0)))
  (alcotest-lwt (and :with-test (>= 1.7.0)))
  (odoc :with-doc)))
