(** Runs an operation: the URL, the headers, the answer and its errors. Used by the generated {!Api}. *)

type spec = {
  operation : string;
  meth : string;  (** [GET], [POST], [PUT], [PATCH] or [DELETE]. *)
  path : string;  (** Below the base URL, its segments encoded. *)
  query : (string * string option) list;
  headers : (string * string option) list;
  accepts_language : bool;
  accepts_image_aliases : bool;
  body : Yojson.Safe.t option;  (** The JSON request body, sent as [application/json]. *)
}

let accept = "application/json, application/problem+json"
let unreserved = function 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '-' | '.' | '_' | '~' -> true | _ -> false

let encode value =
  let buffer = Buffer.create (String.length value) in
  String.iter
    (fun c ->
      if unreserved c then Buffer.add_char buffer c
      else Buffer.add_string buffer (Printf.sprintf "%%%02X" (Char.code c)))
    value;
  Buffer.contents buffer

(** A path segment, percent-encoded ([/] too). *)
let segment = encode

let url (client : Client.t) spec =
  let given = List.filter_map (fun (name, value) -> Option.map (fun v -> (name, v)) value) spec.query in
  let default accepts name value query =
    match value with
    | Some value when accepts && not (List.mem_assoc name query) -> query @ [ (name, value) ]
    | _ -> query
  in
  let query =
    given
    |> default spec.accepts_language "lang" client.Client.language
    |> default spec.accepts_image_aliases "imageAliases" client.Client.image_aliases
  in
  let query = String.concat "&" (List.map (fun (name, value) -> encode name ^ "=" ^ encode value) query) in
  client.Client.base_url ^ spec.path ^ if query = "" then "" else "?" ^ query

let headers (client : Client.t) spec =
  [ ("Accept", accept); ("User-Agent", client.Client.user_agent) ]
  @ (match client.Client.token with Some token -> [ ("Authorization", "Bearer " ^ token) ] | None -> [])
  @ (match spec.body with Some _ -> [ ("Content-Type", "application/json") ] | None -> [])
  @ List.filter_map (fun (name, value) -> Option.map (fun v -> (name, v)) value) spec.headers

let parse body = try Ok (Yojson.Safe.from_string body) with Yojson.Json_error message -> Error message

let send (client : Client.t) spec (decode : 'a Decode.t) : ('a * Meta.t, Error.t) result Lwt.t =
  let request =
    {
      Transport.meth = spec.meth;
      url = url client spec;
      headers = headers client spec;
      body = Option.map Yojson.Safe.to_string spec.body;
      timeout = client.Client.timeout;
    }
  in
  Lwt.map
    (function
      | Error message ->
          Error
            {
              Error.reason = Error.Transport message;
              operation = spec.operation;
              status = None;
              retry_after = None;
              meta = None;
              body = None;
            }
      | Ok (response : Transport.response) -> (
          let meta = Meta.make response.Transport.status response.Transport.headers in
          let error reason =
            Error
              {
                Error.reason;
                operation = spec.operation;
                status = Some response.Transport.status;
                retry_after =
                  Option.bind (Meta.header meta.Meta.headers "retry-after") (fun v ->
                      int_of_string_opt (String.trim v));
                meta = Some meta;
                body = (if response.Transport.body = "" then None else Some response.Transport.body);
              }
          in
          match response.Transport.status with
          | 200 -> (
              match Result.bind (parse response.Transport.body) decode with
              | Ok value -> Ok (value, meta)
              | Error message -> error (Error.Decode message))
          | 304 -> error Error.Not_modified
          | status when status >= 400 -> (
              match Result.bind (parse response.Transport.body) Models.Problem.of_yojson with
              | Ok problem -> error (Error.Api problem)
              | Error _ -> error Error.Status)
          | _ -> error Error.Status))
    (client.Client.transport request)
