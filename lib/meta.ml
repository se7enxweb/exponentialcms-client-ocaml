(** The headers of an answer that a client reads. *)

type t = {
  status : int;  (** The HTTP status. *)
  etag : string option;  (** [ETag]: give it as [?if_none_match] to ask again only for a changed answer. *)
  schema : string option;  (** [X-Exponential-Schema]: the schema hash of the contract the answer follows. *)
  cache_tags : string list;  (** [X-Exponential-Cache-Tags], as a list. *)
  request_id : string option;  (** [X-Request-Id], for the logs of the site. *)
  rate_limit_remaining : int option;  (** [X-RateLimit-Remaining]. *)
  headers : (string * string) list;  (** Every header of the answer, names in lower case. *)
}

(** The first value of a header, by its name in any case. *)
let header headers name =
  let name = String.lowercase_ascii name in
  List.find_map (fun (key, value) -> if String.lowercase_ascii key = name then Some value else None) headers

let tags = function
  | None -> []
  | Some value ->
      String.split_on_char ',' value
      |> List.concat_map (String.split_on_char ' ')
      |> List.map String.trim
      |> List.filter (fun tag -> tag <> "")

let make status headers =
  let headers = List.map (fun (key, value) -> (String.lowercase_ascii key, value)) headers in
  {
    status;
    etag = header headers "etag";
    schema = header headers "x-exponential-schema";
    cache_tags = tags (header headers "x-exponential-cache-tags");
    request_id = header headers "x-request-id";
    rate_limit_remaining =
      Option.bind (header headers "x-ratelimit-remaining") (fun value ->
          int_of_string_opt (String.trim value));
    headers;
  }

(** Whether the answer follows the contract this client was generated from ({!Contract.schema_hash}).
    [Some false] means the site's contract changed: the client still reads what it knows, and a regenerated
    client knows the rest. [None] when the answer did not say. *)
let schema_matches meta = Option.map (String.equal Contract.schema_hash) meta.schema
