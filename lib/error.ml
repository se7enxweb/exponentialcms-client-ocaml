(** Why a request gave no value. *)

type reason =
  | Api of Models.Problem.t
      (** The API answered with an error status and its RFC 9457 problem details ([application/problem+json]).
      *)
  | Not_modified  (** 304: the answer for [?if_none_match] is still current. *)
  | Status  (** An unexpected status without problem details. *)
  | Decode of string  (** The answer is not what the contract says. *)
  | Transport of string  (** No answer: the connection, TLS or the timeout. *)

type t = {
  reason : reason;
  operation : string;  (** The operation ([getContent]). *)
  status : int option;  (** The HTTP status, when there was an answer. *)
  retry_after : int option;  (** [Retry-After] in seconds (429 and 503). *)
  meta : Meta.t option;  (** The headers of the answer, when there was one. *)
  body : string option;  (** The body of an error answer. *)
}

let problem error = match error.reason with Api problem -> Some problem | _ -> None

(** The [code] of the problem details. *)
let code error = match error.reason with Api problem -> Some problem.Models.Problem.code | _ -> None

(** 404: not there, or not readable for the token. *)
let not_found error =
  match error.reason with
  | Api { Models.Problem.code = Models.Problem_code.Not_found; _ } -> true
  | _ -> error.status = Some 404

(** 429: wait {!field-retry_after} seconds. *)
let rate_limited error =
  match error.reason with
  | Api { Models.Problem.code = Models.Problem_code.Rate_limited; _ } -> true
  | _ -> error.status = Some 429

let not_modified error = error.reason = Not_modified

let to_string error =
  let status = match error.status with Some status -> Printf.sprintf " (%d)" status | None -> "" in
  match error.reason with
  | Api { Models.Problem.code; title; detail; _ } ->
      Printf.sprintf "%s%s: %s %s%s" error.operation status (Models.Problem_code.to_string code) title
        (match detail with Some detail -> ": " ^ detail | None -> "")
  | Not_modified -> error.operation ^ status ^ ": not modified"
  | Status -> error.operation ^ status ^ ": unexpected status"
  | Decode message ->
      Printf.sprintf "%s%s: the answer does not follow the contract: %s" error.operation status message
  | Transport message -> Printf.sprintf "%s: no answer: %s" error.operation message

let pp formatter error = Format.pp_print_string formatter (to_string error)
