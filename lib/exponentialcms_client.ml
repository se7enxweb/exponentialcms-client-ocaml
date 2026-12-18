(** The OCaml client of the Exponential content REST API ([/api/content/v1]), generated from the kernel's
    headless contract.

    {[
      let client = Exponentialcms_client.create ~language:"eng-GB" "https://www.example.com/api/content/v1" in
      match Lwt_main.run (Exponentialcms_client.Api.get_content client 57) with
      | Ok content -> print_endline content.Exponentialcms_client.Models.Content.name
      | Error error -> prerr_endline (Exponentialcms_client.Error.to_string error)
    ]} *)

module Models = Models
module Api = Api
module Client = Client
module Error = Error
module Meta = Meta
module Transport = Transport
module Decode = Decode
module Contract = Contract

(** The version of this client. *)
let version = Contract.version

(** The schema hash of the contract this client was generated from. *)
let schema_hash = Contract.schema_hash

(** {!Client.create}. *)
let create = Client.create

(** The content at a URL alias of the site ([GET /resolve]): [resolve client "/About-us"]. The address is sent
    as [urlAlias] and as the deprecated [path]: current kernels take [urlAlias], older ones require [path]. *)
let resolve ?lang ?image_aliases ?if_none_match client url_alias =
  Api.resolve_path ?lang ?image_aliases ?if_none_match ~url_alias ~path:url_alias client

(** A field of a content as a type of the contract: [field content "image" Models.Image.of_yojson]. [Ok None]
    when the content has no such field or it is empty. *)
let field (content : Models.Content.t) name (decode : 'a Decode.t) : ('a option, string) result =
  match List.assoc_opt name content.Models.Content.fields with
  | None | Some `Null -> Ok None
  | Some json ->
      Result.map_error (fun message -> name ^ ": " ^ message) (Result.map Option.some (decode json))
