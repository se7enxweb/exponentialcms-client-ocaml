(** The settings every request of a client reads. *)

type t = {
  base_url : string;  (** The API, [https://www.example.com/api/content/v1]. *)
  language : string option;  (** [lang] of every request that does not set its own ([eng-GB]). *)
  image_aliases : string option;  (** [imageAliases] of every request that does not set its own. *)
  token : string option;
      (** The bearer token: a personal API key [expk_...] or an OAuth2 access token. Without one the requests run
          as the anonymous user. *)
  user_agent : string;
  timeout : float;  (** Seconds. *)
  transport : Transport.t;
}

let default_user_agent = "exponentialcms-client-ocaml/" ^ Contract.version

let create ?language ?image_aliases ?token ?(user_agent = default_user_agent) ?(timeout = 30.0)
    ?(transport = Transport.cohttp) base_url =
  let base_url =
    if String.length base_url > 0 && base_url.[String.length base_url - 1] = '/' then
      String.sub base_url 0 (String.length base_url - 1)
    else base_url
  in
  { base_url; language; image_aliases; token; user_agent; timeout; transport }
(** [create "https://www.example.com/api/content/v1"]: a client with a timeout of 30 seconds on cohttp. *)

let pp formatter client =
  Format.fprintf formatter "<Exponential client %s%s>" client.base_url
    (match client.token with Some _ -> " with a token" | None -> "")
(** Prints the client without its token. *)
