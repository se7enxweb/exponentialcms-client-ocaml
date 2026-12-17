(** The JSON decoders the generated models are built from. Each gives [Ok value] or [Error message], the
    message naming where the answer did not follow the contract. *)

type 'a t = Yojson.Safe.t -> ('a, string) result
(** A decoder. *)

let ( let* ) = Result.bind

let[@warning "-11"] kind (json : Yojson.Safe.t) =
  match json with
  | `Null -> "null"
  | `Bool _ -> "a boolean"
  | `Int _ | `Intlit _ -> "an integer"
  | `Float _ -> "a number"
  | `String _ -> "a string"
  | `List _ -> "an array"
  | `Assoc _ -> "an object"
  | _ -> "another value"

let expected what json = Error (Printf.sprintf "expected %s, got %s" what (kind json))
let string : string t = function `String s -> Ok s | json -> expected "a string" json

let int : int t = function
  | `Int i -> Ok i
  | `Intlit s -> Error (Printf.sprintf "the integer %s is too large" s)
  | json -> expected "an integer" json

let float : float t = function
  | `Float f -> Ok f
  | `Int i -> Ok (float_of_int i)
  | `Intlit s -> Ok (float_of_string s)
  | json -> expected "a number" json

let bool : bool t = function `Bool b -> Ok b | json -> expected "a boolean" json

(** Any value, as it came. *)
let json : Yojson.Safe.t t = fun json -> Ok json

(** An object, as its members. *)
let assoc : (string * Yojson.Safe.t) list t = function
  | `Assoc fields -> Ok fields
  | json -> expected "an object" json

let nullable (decode : 'a t) : 'a option t = function
  | `Null -> Ok None
  | json -> Result.map Option.some (decode json)

let list (decode : 'a t) : 'a list t = function
  | `List items ->
      let rec loop index acc = function
        | [] -> Ok (List.rev acc)
        | item :: rest -> (
            match decode item with
            | Ok value -> loop (index + 1) (value :: acc) rest
            | Error message -> Error (Printf.sprintf "[%d]: %s" index message))
      in
      loop 0 [] items
  | json -> expected "an array" json

(** An object whose members all have one type (additionalProperties), as its members. *)
let map (decode : 'a t) : (string * 'a) list t = function
  | `Assoc fields ->
      let rec loop acc = function
        | [] -> Ok (List.rev acc)
        | (name, item) :: rest -> (
            match decode item with
            | Ok value -> loop ((name, value) :: acc) rest
            | Error message -> Error (Printf.sprintf "%s: %s" name message))
      in
      loop [] fields
  | json -> expected "an object" json

let obj name (json : Yojson.Safe.t) =
  match json with
  | `Assoc fields -> Ok fields
  | json -> Error (Printf.sprintf "%s: expected an object, got %s" name (kind json))

(** A member that must be there. *)
let required fields name (decode : 'a t) =
  match List.assoc_opt name fields with
  | None -> Error (Printf.sprintf "%s is missing" name)
  | Some json -> Result.map_error (fun message -> name ^ ": " ^ message) (decode json)

(** A member that may be absent or null. *)
let optional fields name (decode : 'a t) =
  match List.assoc_opt name fields with
  | None | Some `Null -> Ok None
  | Some json ->
      Result.map_error (fun message -> name ^ ": " ^ message) (Result.map Option.some (decode json))
