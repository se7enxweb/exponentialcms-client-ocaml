(* The client against a stub transport (no network) and, for the cohttp transport, a server on the loopback. *)

module E = Exponentialcms_client
module M = E.Models

let ( let* ) = Lwt.bind
let read file = In_channel.with_open_bin (Filename.concat "fixtures" file) In_channel.input_all
let base = "https://www.example.com/api/content/v1"

(* A transport that records the request and answers with a fixed response. *)
let stub ?(status = 200) ?(headers = []) body =
  let seen = ref None in
  let transport (request : E.Transport.request) =
    seen := Some request;
    Lwt.return (Ok { E.Transport.status; headers; body })
  in
  (transport, seen)

let request seen = match !seen with Some r -> r | None -> Alcotest.fail "no request was sent"
let header (r : E.Transport.request) name = List.assoc_opt name r.E.Transport.headers
let ok = function Ok value -> value | Error error -> Alcotest.fail (E.Error.to_string error)
let error = function Ok _ -> Alcotest.fail "expected an error" | Error error -> error

let test_get_content _ () =
  let transport, seen = stub (read "content.json") ~headers:[ ("etag", "\"v1\"") ] in
  let client = E.create ~language:"eng-GB" ~token:"expk_secret" ~transport base in
  let* result = E.Api.get_content_with_meta client 57 in
  let content, meta = ok result in
  let r = request seen in
  Alcotest.(check string) "url" (base ^ "/content/57?lang=eng-GB") r.E.Transport.url;
  Alcotest.(check (option string)) "token" (Some "Bearer expk_secret") (header r "Authorization");
  Alcotest.(check (option string))
    "accept" (Some "application/json, application/problem+json") (header r "Accept");
  Alcotest.(check (option string))
    "agent"
    (Some ("exponentialcms-client-ocaml/" ^ E.version))
    (header r "User-Agent");
  Alcotest.(check int) "id" 57 content.M.Content.id;
  Alcotest.(check string) "name" "Hello" content.M.Content.name;
  Alcotest.(check (list string)) "languages" [ "eng-GB"; "ger-DE" ] content.M.Content.languages;
  Alcotest.(check (option int))
    "location" (Some 59)
    (Option.map (fun (l : M.Location.t) -> l.M.Location.id) content.M.Content.location);
  Alcotest.(check (option string)) "etag" (Some "\"v1\"") meta.E.Meta.etag;
  Lwt.return_unit

let test_fields _ () =
  let transport, _ = stub (read "content.json") in
  let client = E.create ~transport base in
  let* result = E.Api.get_content client 57 in
  let content = ok result in
  (match E.field content "image" M.Image.of_yojson with
  | Ok (Some image) ->
      Alcotest.(check (option int)) "width" (Some 800) image.M.Image.width;
      Alcotest.(check (option int))
        "focal x" (Some 50)
        (Option.map (fun (p : M.Image_focal_point.t) -> p.M.Image_focal_point.x) image.M.Image.focal_point);
      Alcotest.(check int) "variations" 1 (List.length image.M.Image.variations)
  | Ok None -> Alcotest.fail "no image"
  | Error message -> Alcotest.fail message);
  (match E.field content "intro" M.Rich_text.of_yojson with
  | Ok (Some text) -> Alcotest.(check (option string)) "text" (Some "Hi") text.M.Rich_text.text
  | _ -> Alcotest.fail "no intro");
  (match E.field content "related" (E.Decode.list M.Content_reference.of_yojson) with
  | Ok (Some [ reference ]) -> Alcotest.(check int) "related" 60 reference.M.Content_reference.id
  | _ -> Alcotest.fail "no related");
  Alcotest.(check bool) "empty" true (E.field content "empty" E.Decode.string = Ok None);
  Alcotest.(check bool) "absent" true (E.field content "nothing" E.Decode.string = Ok None);
  Alcotest.(check bool) "wrong type" true (Result.is_error (E.field content "title" E.Decode.int));
  Lwt.return_unit

let test_nested_custom_tags _ () =
  let transport, _ = stub (read "content.json") in
  let client = E.create ~transport base in
  let* result = E.Api.get_content client 57 in
  let content = ok result in
  (match E.field content "intro" M.Rich_text.of_yojson with
  | Ok
      (Some
         { M.Rich_text.custom_tags = [ ({ M.Rich_text_custom_tag.children = [ quote ]; _ } as factbox) ]; _ })
    ->
      Alcotest.(check string) "tag" "factbox" factbox.M.Rich_text_custom_tag.name;
      Alcotest.(check string) "tag in the tag" "quote" quote.M.Rich_text_custom_tag.name;
      Alcotest.(check (list string))
        "two levels down" [ "sub" ]
        (List.map
           (fun (t : M.Rich_text_custom_tag.t) -> t.M.Rich_text_custom_tag.name)
           quote.M.Rich_text_custom_tag.children);
      let json = M.Rich_text_custom_tag.to_yojson factbox in
      Alcotest.(check bool) "encoded and decoded" true (M.Rich_text_custom_tag.of_yojson json = Ok factbox);
      let stored =
        Yojson.Safe.Util.(
          Yojson.Safe.from_string (read "content.json")
          |> member "fields" |> member "intro" |> member "customTags" |> index 0)
      in
      Alcotest.(check bool) "the JSON of the API" true (Yojson.Safe.equal stored json)
  | Ok _ -> Alcotest.fail "not one custom tag with one tag in it"
  | Error message -> Alcotest.fail message);
  Lwt.return_unit

let test_list_children _ () =
  let transport, seen = stub (read "page.json") in
  let client = E.create ~language:"eng-GB" ~image_aliases:"large" ~transport base in
  let* result =
    E.Api.list_children ~lang:"ger-DE" ~limit:2 ~sort:`Published ~order:`Desc ~class_:"article,folder" client
      2
  in
  let page = ok result in
  Alcotest.(check string)
    "url"
    (base
   ^ "/locations/2/children?lang=ger-DE&limit=2&sort=PUBLISHED&order=DESC&class=article%2Cfolder&imageAliases=large"
    )
    (request seen).E.Transport.url;
  Alcotest.(check int) "total" 42 page.M.Content_page.total;
  Alcotest.(check (option string)) "cursor" (Some "ZXhwOjk=") page.M.Content_page.next_cursor;
  Alcotest.(check (option string)) "prev" None page.M.Content_page.links.M.Page_links.prev;
  Lwt.return_unit

let test_encoding _ () =
  let transport, seen = stub (read "content.json") in
  let client = E.create ~transport (base ^ "/") in
  let* _ = E.Api.get_content_by_remote_id client "a/b c" in
  Alcotest.(check string) "segment" (base ^ "/content/remote/a%2Fb%20c") (request seen).E.Transport.url;
  let transport, seen = stub (read "page.json") in
  let client = E.create ~transport base in
  let* _ = E.Api.search ~parent_location_id:2 client "café & co" in
  Alcotest.(check string)
    "query"
    (base ^ "/search?q=caf%C3%A9%20%26%20co&parentLocationId=2")
    (request seen).E.Transport.url;
  Lwt.return_unit

let test_version _ () =
  let transport, _ = stub (read "version.json") ~headers:[ ("x-exponential-schema", E.schema_hash) ] in
  let client = E.create ~transport base in
  let* result = E.Api.get_version_with_meta client in
  let version, meta = ok result in
  Alcotest.(check int) "api" 1 version.M.Version.api;
  Alcotest.(check bool) "graphql" true version.M.Version.graphql.M.Version_graphql.enabled;
  Alcotest.(check (option bool)) "schema" (Some true) (E.Meta.schema_matches meta);
  Lwt.return_unit

let problem code status =
  Printf.sprintf
    {|{"type":"about:blank","title":"Problem","status":%d,"code":"%s","detail":"why","requestId":"r1"}|}
    status code

let test_not_found _ () =
  let transport, _ = stub ~status:404 (problem "not_found" 404) in
  let client = E.create ~transport base in
  let* result = E.Api.get_content client 1 in
  let e = error result in
  Alcotest.(check bool) "not found" true (E.Error.not_found e);
  Alcotest.(check bool) "code" true (E.Error.code e = Some M.Problem_code.Not_found);
  Alcotest.(check (option int)) "status" (Some 404) e.E.Error.status;
  Lwt.return_unit

let test_rate_limited _ () =
  let transport, _ = stub ~status:429 ~headers:[ ("retry-after", "7") ] (problem "rate_limited" 429) in
  let client = E.create ~transport base in
  let* result = E.Api.list_classes client in
  let e = error result in
  Alcotest.(check bool) "rate limited" true (E.Error.rate_limited e);
  Alcotest.(check (option int)) "retry after" (Some 7) e.E.Error.retry_after;
  Lwt.return_unit

let test_unknown_code _ () =
  let transport, _ = stub ~status:400 (problem "brand_new" 400) in
  let client = E.create ~transport base in
  let* result = E.Api.get_class client "article" in
  Alcotest.(check bool) "other" true (E.Error.code (error result) = Some (M.Problem_code.Other "brand_new"));
  Lwt.return_unit

let test_not_modified _ () =
  let transport, seen = stub ~status:304 "" in
  let client = E.create ~transport base in
  let* result = E.Api.get_location ~if_none_match:"\"v1\"" client 2 in
  Alcotest.(check bool) "not modified" true (E.Error.not_modified (error result));
  Alcotest.(check (option string)) "if-none-match" (Some "\"v1\"") (header (request seen) "If-None-Match");
  Lwt.return_unit

let test_decode_error _ () =
  let transport, _ = stub {|{"id":"57"}|} in
  let client = E.create ~transport base in
  let* result = E.Api.get_content client 57 in
  (match (error result).E.Error.reason with
  | E.Error.Decode _ -> ()
  | _ -> Alcotest.fail "expected a decode error");
  let transport, _ = stub "<html>" in
  let* result = E.resolve (E.create ~transport base) "/" in
  (match (error result).E.Error.reason with E.Error.Decode _ -> () | _ -> Alcotest.fail "not JSON");
  let transport, _ = stub ~status:500 "<html>" in
  let* result = E.resolve (E.create ~transport base) "/" in
  (match (error result).E.Error.reason with
  | E.Error.Status -> ()
  | _ -> Alcotest.fail "expected a status error");
  Lwt.return_unit

let test_resolve _ () =
  let transport, seen = stub (read "content.json") in
  let* result = E.resolve (E.create ~transport base) "/About us" in
  ignore (ok result);
  Alcotest.(check string)
    "both"
    (base ^ "/resolve?urlAlias=%2FAbout%20us&path=%2FAbout%20us")
    (request seen).E.Transport.url;
  Alcotest.(check string) "get" "GET" (request seen).E.Transport.meth;
  Alcotest.(check (option string)) "no body" None (request seen).E.Transport.body;
  Lwt.return_unit

let test_post_body _ () =
  let transport, seen = stub {|{"status":"DONE","contentId":57,"nodeId":59,"version":null}|} in
  let client = E.create ~transport base in
  let* result =
    E.Api.editorial_location_move client 59 { M.Editorial_location_move_request.new_parent_node_id = 2 }
  in
  let moved = ok result in
  Alcotest.(check (option int)) "node" (Some 59) moved.M.Editorial_content_result.node_id;
  Alcotest.(check (option int)) "version" None moved.M.Editorial_content_result.version;
  let r = request seen in
  Alcotest.(check string) "method" "POST" r.E.Transport.meth;
  Alcotest.(check string) "url" (base ^ "/editorial/locations/59/move") r.E.Transport.url;
  Alcotest.(check (option string)) "body" (Some {|{"newParentNodeId":2}|}) r.E.Transport.body;
  Alcotest.(check (option string)) "content type" (Some "application/json") (header r "Content-Type");
  Lwt.return_unit

let test_forbidden_write _ () =
  let transport, _ = stub ~status:403 (problem "forbidden" 403) in
  let client = E.create ~transport base in
  let* result =
    E.Api.editorial_location_move client 59 { M.Editorial_location_move_request.new_parent_node_id = 2 }
  in
  let e = error result in
  Alcotest.(check bool) "code" true (E.Error.code e = Some M.Problem_code.Forbidden);
  Alcotest.(check (option int)) "status" (Some 403) e.E.Error.status;
  Lwt.return_unit

let test_list_parameter _ () =
  let transport, seen = stub {|{"items":[]}|} in
  let* result = E.Api.access_check (E.create ~transport base) [ "content/read"; "content/edit" ] in
  ignore (ok result);
  Alcotest.(check string)
    "comma separated"
    (base ^ "/access/check?functions=content%2Fread%2Ccontent%2Fedit")
    (request seen).E.Transport.url;
  Lwt.return_unit

let test_transport_error _ () =
  let transport _ = Lwt.return (Error "refused") in
  let* result = E.Api.get_content (E.create ~transport base) 57 in
  (match (error result).E.Error.reason with
  | E.Error.Transport "refused" -> ()
  | _ -> Alcotest.fail "transport");
  Lwt.return_unit

let test_openapi _ () =
  let transport, _ = stub {|{"openapi":"3.1.0"}|} in
  let* result = E.Api.get_open_api_document (E.create ~transport base) in
  Alcotest.(check bool) "document" true (ok result = `Assoc [ ("openapi", `String "3.1.0") ]);
  Lwt.return_unit

let test_pp _ () =
  let client = E.create ~token:"expk_secret" base in
  let text = Format.asprintf "%a" E.Client.pp client in
  let contains text part =
    let n = String.length part in
    let rec at i = i + n <= String.length text && (String.sub text i n = part || at (i + 1)) in
    at 0
  in
  Alcotest.(check bool) "no token" false (contains text "expk_secret");
  Lwt.return_unit

(* One HTTP/1.1 answer on 127.0.0.1, read by the cohttp transport. *)
let test_cohttp _ () =
  let socket = Lwt_unix.socket Unix.PF_INET Unix.SOCK_STREAM 0 in
  let* () = Lwt_unix.bind socket (Unix.ADDR_INET (Unix.inet_addr_loopback, 0)) in
  Lwt_unix.listen socket 1;
  let port = match Lwt_unix.getsockname socket with Unix.ADDR_INET (_, port) -> port | _ -> 0 in
  let request_line = ref "" in
  let server =
    let* connection, _ = Lwt_unix.accept socket in
    let input = Lwt_io.of_fd ~mode:Lwt_io.input connection in
    let output = Lwt_io.of_fd ~mode:Lwt_io.output connection in
    let* line = Lwt_io.read_line input in
    request_line := line;
    let rec headers () =
      let* line = Lwt_io.read_line input in
      if String.trim line = "" then Lwt.return_unit else headers ()
    in
    let* () = headers () in
    let body = read "version.json" in
    let* () =
      Lwt_io.write output
        (Printf.sprintf
           "HTTP/1.1 200 OK\r\n\
            Content-Type: application/json\r\n\
            ETag: \"v9\"\r\n\
            Content-Length: %d\r\n\
            Connection: close\r\n\
            \r\n\
            %s"
           (String.length body) body)
    in
    let* () = Lwt_io.flush output in
    Lwt_unix.close connection
  in
  let client = E.create ~timeout:10.0 (Printf.sprintf "http://127.0.0.1:%d/api/content/v1" port) in
  let* result = E.Api.get_version_with_meta client in
  let* () = server in
  let* () = Lwt_unix.close socket in
  let version, meta = ok result in
  Alcotest.(check string) "request" "GET /api/content/v1/version HTTP/1.1" (String.trim !request_line);
  Alcotest.(check int) "classes" 95 version.M.Version.classes;
  Alcotest.(check (option string)) "etag" (Some "\"v9\"") meta.E.Meta.etag;
  Lwt.return_unit

let () =
  Lwt_main.run
    (Alcotest_lwt.run "exponentialcms-client"
       [
         ( "api",
           [
             Alcotest_lwt.test_case "get_content" `Quick test_get_content;
             Alcotest_lwt.test_case "fields" `Quick test_fields;
             Alcotest_lwt.test_case "nested custom tags" `Quick test_nested_custom_tags;
             Alcotest_lwt.test_case "list_children" `Quick test_list_children;
             Alcotest_lwt.test_case "encoding" `Quick test_encoding;
             Alcotest_lwt.test_case "version" `Quick test_version;
             Alcotest_lwt.test_case "openapi" `Quick test_openapi;
             Alcotest_lwt.test_case "resolve" `Quick test_resolve;
             Alcotest_lwt.test_case "post body" `Quick test_post_body;
             Alcotest_lwt.test_case "list parameter" `Quick test_list_parameter;
           ] );
         ( "errors",
           [
             Alcotest_lwt.test_case "not found" `Quick test_not_found;
             Alcotest_lwt.test_case "rate limited" `Quick test_rate_limited;
             Alcotest_lwt.test_case "unknown code" `Quick test_unknown_code;
             Alcotest_lwt.test_case "not modified" `Quick test_not_modified;
             Alcotest_lwt.test_case "forbidden write" `Quick test_forbidden_write;
             Alcotest_lwt.test_case "decode" `Quick test_decode_error;
             Alcotest_lwt.test_case "transport" `Quick test_transport_error;
           ] );
         ( "client",
           [ Alcotest_lwt.test_case "pp" `Quick test_pp; Alcotest_lwt.test_case "cohttp" `Quick test_cohttp ]
         );
       ])
