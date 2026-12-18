(** How a request reaches the server. The default is {!cohttp} (cohttp-lwt-unix); tests and other HTTP stacks
    give their own function. *)

type request = {
  meth : string;  (** [GET], [POST], [PUT], [PATCH] or [DELETE]. *)
  url : string;
  headers : (string * string) list;
  body : string option;  (** The request body (JSON), with its [Content-Type] in [headers]. *)
  timeout : float;  (** Seconds. *)
}

type response = { status : int; headers : (string * string) list;  (** Names in lower case. *) body : string }

type t = request -> (response, string) result Lwt.t
(** A transport: [Error message] when there is no answer. *)

let rng = lazy (Mirage_crypto_rng_unix.use_default ())

(** HTTP and HTTPS on cohttp-lwt-unix; HTTPS through ocaml-tls, with the system's CA certificates. *)
let cohttp : t =
 fun request ->
  Lazy.force rng;
  let open Lwt.Syntax in
  let call =
    Lwt.catch
      (fun () ->
        let headers = Cohttp.Header.of_list request.headers in
        let* response, body =
          Cohttp_lwt_unix.Client.call ~headers
            ?body:(Option.map Cohttp_lwt.Body.of_string request.body)
            (Cohttp.Code.method_of_string request.meth)
            (Uri.of_string request.url)
        in
        let* body = Cohttp_lwt.Body.to_string body in
        let status = Cohttp.Code.code_of_status (Cohttp.Response.status response) in
        let headers =
          Cohttp.Header.to_list (Cohttp.Response.headers response)
          |> List.map (fun (key, value) -> (String.lowercase_ascii key, value))
        in
        Lwt.return (Ok { status; headers; body }))
      (fun exn -> Lwt.return (Error (Printexc.to_string exn)))
  in
  let timeout =
    let* () = Lwt_unix.sleep request.timeout in
    Lwt.return (Error (Printf.sprintf "no answer within %g seconds" request.timeout))
  in
  Lwt.pick [ call; timeout ]
