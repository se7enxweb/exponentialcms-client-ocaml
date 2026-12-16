(* Lists the content below a location, page by page:
   dune exec examples/children.exe -- https://www.example.com/api/content/v1 2 eng-GB *)

module E = Exponentialcms_client
module M = E.Models

let rec pages client location cursor count =
  let open Lwt.Syntax in
  let* result = E.Api.list_children ?cursor ~limit:25 client location in
  match result with
  | Error error ->
      prerr_endline (E.Error.to_string error);
      Lwt.return 1
  | Ok page -> (
      List.iter
        (fun (item : M.Content.t) ->
          Printf.printf "%d %s (%s)\n" item.M.Content.id item.M.Content.name item.M.Content.class_identifier)
        page.M.Content_page.items;
      let count = count + List.length page.M.Content_page.items in
      match page.M.Content_page.next_cursor with
      | Some cursor when count < 100 -> pages client location (Some cursor) count
      | _ ->
          Printf.printf "%d of %d\n" count page.M.Content_page.total;
          Lwt.return 0)

let () =
  match Array.to_list Sys.argv with
  | _ :: url :: location :: rest ->
      let language = match rest with language :: _ -> Some language | [] -> None in
      let client = E.create ?language ?token:(Sys.getenv_opt "EXPONENTIAL_API_KEY") url in
      exit (Lwt_main.run (pages client (int_of_string location) None 0))
  | _ ->
      prerr_endline "usage: children <api url> <location id> [language]";
      exit 2
