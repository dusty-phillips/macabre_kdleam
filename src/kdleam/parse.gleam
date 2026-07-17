import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import kdleam/comment
import kdleam/document.{
  type KdlDocument, type KdlEntry, type KdlNode, type KdlValue,
}
import kdleam/error.{type KdlError}
import kdleam/number
import kdleam/scanner.{type Scanner}
import kdleam/string as kstring

@internal
pub fn parse(input: String) -> Result(KdlDocument, KdlError) {
  let s = scanner.new(input) |> scanner.skip_bom
  use s1 <- result.try(skip_version_marker(s))
  use result <- result.try(parse_nodes(s1, scanner.TopLevel))
  let #(nodes, s2) = result
  use s3 <- result.try(comment.skip_line_space(s2))
  case scanner.peek(s3) {
    None -> Ok(document.KdlDocument(nodes: nodes))
    Some(ch) -> Error(scanner.make_error(s3, error.UnexpectedChar(ch)))
  }
}

fn skip_version_marker(s: Scanner) -> Result(Scanner, KdlError) {
  let #(ok1, s1) = scanner.consume_token(s, "/-")
  case ok1 {
    False -> Ok(s)
    True -> {
      use s2 <- result.try(comment.skip_ws(s1))
      let #(ok2, s3) = scanner.consume_token(s2, "kdl-version")
      case ok2 {
        False -> Ok(s)
        True -> {
          use result <- result.try(comment.skip_node_space(s3))
          let #(had_space, version_start) = result
          case had_space {
            True -> finish_version_marker(version_start)
            False -> Ok(s)
          }
        }
      }
    }
  }
}

fn finish_version_marker(s: Scanner) -> Result(Scanner, KdlError) {
  case scanner.peek(s) {
    Some("2") -> {
      let #(_, after_version) = scanner.advance(s)
      use after_ws <- result.try(comment.skip_ws(after_version))
      case scanner.peek(after_ws) {
        None -> Ok(after_ws)
        Some(ch) ->
          case scanner.is_newline(ch) {
            True -> {
              let #(_, after_newline) = scanner.consume_newline(after_ws)
              Ok(after_newline)
            }
            False ->
              Error(scanner.make_error(after_ws, error.UnexpectedChar(ch)))
          }
      }
    }
    Some(ch) -> Error(scanner.make_error(s, error.UnexpectedChar(ch)))
    None -> Error(scanner.make_error(s, error.UnexpectedEof))
  }
}

fn parse_nodes(
  s: Scanner,
  ctx: scanner.NodeContext,
) -> Result(#(List(KdlNode), Scanner), KdlError) {
  parse_nodes_loop(s, ctx, [])
}

fn parse_nodes_loop(
  s: Scanner,
  ctx: scanner.NodeContext,
  acc: List(KdlNode),
) -> Result(#(List(KdlNode), Scanner), KdlError) {
  use s1 <- result.try(comment.skip_line_space(s))
  case ctx, scanner.peek(s1), scanner.is_eof(s1) {
    scanner.InChildren, Some("}"), _ -> Ok(#(list.reverse(acc), s1))
    _, _, True -> Ok(#(list.reverse(acc), s1))
    _, _, _ -> {
      use sd <- result.try(try_consume_slashdash(s1))
      let #(slashdash, s2) = sd
      use s3 <- result.try(comment.skip_line_space(s2))
      case ctx, scanner.peek(s3), scanner.is_eof(s3), slashdash {
        scanner.InChildren, Some("}"), _, True ->
          Error(scanner.make_error(s3, error.InvalidSlashdash))
        _, _, True, True ->
          Error(scanner.make_error(s3, error.InvalidSlashdash))
        _, _, _, _ -> {
          use parsed <- result.try(parse_base_node(s3))
          let #(maybe_node, s4) = parsed
          let acc2 = case maybe_node, slashdash {
            Some(node), False -> [node, ..acc]
            _, _ -> acc
          }
          case maybe_node, scanner.peek(s4) {
            None, Some(";") ->
              Error(scanner.make_error(s4, error.UnexpectedChar(";")))
            _, _ ->
              case ctx, scanner.peek(s4) {
                scanner.InChildren, Some("}") -> parse_nodes_loop(s4, ctx, acc2)
                _, _ -> {
                  use s5 <- result.try(skip_node_terminator(s4, ctx))
                  parse_nodes_loop(s5, ctx, acc2)
                }
              }
          }
        }
      }
    }
  }
}

fn try_consume_slashdash(s: Scanner) -> Result(#(Bool, Scanner), KdlError) {
  let #(ok, s1) = scanner.consume_token(s, "/-")
  case ok {
    True -> {
      use s2 <- result.try(comment.skip_line_space(s1))
      Ok(#(True, s2))
    }
    False -> Ok(#(False, s))
  }
}

fn skip_node_terminator(
  s: Scanner,
  ctx: scanner.NodeContext,
) -> Result(Scanner, KdlError) {
  use space <- result.try(comment.skip_node_space(s))
  let #(_, s) = space
  case scanner.peek(s) {
    Some(";") -> {
      let #(_, next) = scanner.advance(s)
      Ok(next)
    }
    Some("/") ->
      case scanner.peek_next(s) {
        Some("/") -> {
          let #(_, s1) = scanner.advance(s)
          let #(_, s2) = scanner.advance(s1)
          use s3 <- result.try(comment.skip_single_line_comment(s2))
          let #(_, s4) = scanner.consume_newline(s3)
          Ok(s4)
        }
        _ -> Error(scanner.make_error(s, error.UnexpectedChar("/")))
      }
    Some(ch) ->
      case scanner.is_newline(ch) {
        True -> {
          let #(_, next) = scanner.consume_newline(s)
          Ok(next)
        }
        False ->
          case ch == "}" && ctx == scanner.InChildren {
            True -> Ok(s)
            False -> Error(scanner.make_error(s, error.UnexpectedChar(ch)))
          }
      }
    None -> Ok(s)
  }
}

fn parse_base_node(
  s: Scanner,
) -> Result(#(Option(KdlNode), Scanner), KdlError) {
  use ty_result <- result.try(try_parse_type_annotation(s))
  let #(ty, s1) = ty_result
  use s2 <- result.try(case ty {
    Some(_) -> skip_type_node_space(s1)
    None -> Ok(s1)
  })
  use name_result <- result.try(kstring.parse_string_if_available(s2))
  case name_result {
    #(Some(name), s3) -> parse_node_tail(s3, name, ty, [], None)
    #(None, _) ->
      case ty {
        Some(_) -> Error(scanner.make_error(s2, error.UnexpectedEof))
        None -> Ok(#(None, s))
      }
  }
}

fn parse_node_tail(
  s: Scanner,
  name: String,
  ty: Option(String),
  entries: List(KdlEntry),
  children: Option(List(KdlNode)),
) -> Result(#(Option(KdlNode), Scanner), KdlError) {
  use space <- result.try(comment.skip_node_space(s))
  let #(had_space, s1) = space
  case had_space, scanner.peek(s1), scanner.peek_next(s1) {
    False, Some("{"), _ -> parse_children(s1, name, ty, entries)
    False, Some("/"), Some("-") ->
      parse_entry_or_child(s1, name, ty, entries, children)
    False, _, _ ->
      Ok(#(
        Some(document.KdlNode(
          ty: ty,
          name: name,
          entries: list.reverse(entries),
          children: children,
        )),
        s1,
      ))
    _, _, _ -> parse_entry_or_child(s1, name, ty, entries, children)
  }
}

fn parse_entry_or_child(
  s: Scanner,
  name: String,
  ty: Option(String),
  entries: List(KdlEntry),
  children: Option(List(KdlNode)),
) -> Result(#(Option(KdlNode), Scanner), KdlError) {
  use sd <- result.try(try_consume_entry_slashdash(s))
  let #(slashdash, s1) = sd
  case scanner.peek(s1) {
    Some("{") ->
      case slashdash {
        True -> parse_discarded_children(s1, name, ty, entries, children)
        False -> parse_children(s1, name, ty, entries)
      }
    _ -> {
      use parsed <- result.try(try_parse_entry(s1))
      case parsed {
        #(Some(entry), s2) ->
          parse_node_tail(
            s2,
            name,
            ty,
            case slashdash {
              True -> entries
              False -> [entry, ..entries]
            },
            children,
          )
        #(None, _) ->
          Ok(#(
            Some(document.KdlNode(
              ty: ty,
              name: name,
              entries: list.reverse(entries),
              children: children,
            )),
            s1,
          ))
      }
    }
  }
}

fn parse_children(
  s: Scanner,
  name: String,
  ty: Option(String),
  entries: List(KdlEntry),
) -> Result(#(Option(KdlNode), Scanner), KdlError) {
  let #(_, s1) = scanner.advance(s)
  use result <- result.try(parse_nodes(s1, scanner.InChildren))
  let #(kids, s2) = result
  use s3 <- result.try(scanner.expect(s2, "}"))
  use s4 <- result.try(consume_slashdash_children(s3))
  Ok(#(
    Some(document.KdlNode(
      ty: ty,
      name: name,
      entries: list.reverse(entries),
      children: Some(kids),
    )),
    s4,
  ))
}

fn consume_slashdash_children(s: Scanner) -> Result(Scanner, KdlError) {
  use space <- result.try(comment.skip_node_space(s))
  let #(_, s1) = space
  let #(ok, s2) = scanner.consume_token(s1, "/-")
  case ok {
    False -> Ok(s)
    True -> {
      use s3 <- result.try(comment.skip_line_space(s2))
      case scanner.peek(s3) {
        Some("{") -> {
          let #(_, s4) = scanner.advance(s3)
          use parsed <- result.try(parse_nodes(s4, scanner.InChildren))
          let #(_, s5) = parsed
          use s6 <- result.try(scanner.expect(s5, "}"))
          consume_slashdash_children(s6)
        }
        _ -> Ok(s)
      }
    }
  }
}

fn parse_discarded_children(
  s: Scanner,
  name: String,
  ty: Option(String),
  entries: List(KdlEntry),
  children: Option(List(KdlNode)),
) -> Result(#(Option(KdlNode), Scanner), KdlError) {
  let #(_, s1) = scanner.advance(s)
  use result <- result.try(parse_nodes(s1, scanner.InChildren))
  let #(_, s2) = result
  use s3 <- result.try(scanner.expect(s2, "}"))
  use space <- result.try(comment.skip_node_space(s3))
  let #(_, s4) = space
  case scanner.peek(s4) {
    Some("{") -> parse_children(s4, name, ty, entries)
    Some("/") -> parse_node_tail(s4, name, ty, entries, children)
    Some(";") | Some("}") | None ->
      Ok(#(
        Some(document.KdlNode(
          ty: ty,
          name: name,
          entries: list.reverse(entries),
          children: children,
        )),
        s4,
      ))
    Some(ch) ->
      case scanner.is_newline(ch) {
        True ->
          Ok(#(
            Some(document.KdlNode(
              ty: ty,
              name: name,
              entries: list.reverse(entries),
              children: children,
            )),
            s4,
          ))
        False -> Error(scanner.make_error(s4, error.InvalidSlashdash))
      }
  }
}

fn try_consume_entry_slashdash(
  s: Scanner,
) -> Result(#(Bool, Scanner), KdlError) {
  let #(ok, s1) = scanner.consume_token(s, "/-")
  case ok {
    False -> Ok(#(False, s))
    True -> {
      use s2 <- result.try(comment.skip_line_space(s1))
      case scanner.peek(s2) {
        Some("}") | Some(";") | None ->
          Error(scanner.make_error(s2, error.InvalidSlashdash))
        _ -> Ok(#(True, s2))
      }
    }
  }
}

fn try_parse_type_annotation(
  s: Scanner,
) -> Result(#(Option(String), Scanner), KdlError) {
  case scanner.peek(s) {
    Some("(") -> {
      let #(_, s1) = scanner.advance(s)
      use space1 <- result.try(comment.skip_node_space(s1))
      let #(_, s2) = space1
      use parsed <- result.try(kstring.parse_string(s2))
      let #(ty, s3) = parsed
      use space2 <- result.try(comment.skip_node_space(s3))
      let #(_, s4) = space2
      use s5 <- result.try(scanner.expect(s4, ")"))
      Ok(#(Some(ty), s5))
    }
    _ -> Ok(#(None, s))
  }
}

fn skip_type_node_space(s: Scanner) -> Result(Scanner, KdlError) {
  use space <- result.try(comment.skip_node_space(s))
  let #(_, next) = space
  Ok(next)
}

fn try_parse_entry(
  s: Scanner,
) -> Result(#(Option(KdlEntry), Scanner), KdlError) {
  use ty_result <- result.try(try_parse_type_annotation(s))
  let #(ty, s1) = ty_result
  use s2 <- result.try(case ty {
    Some(_) -> skip_type_node_space(s1)
    None -> Ok(s1)
  })
  case scanner.peek(s2) {
    Some("#") -> parse_hash_entry(s2, ty)
    _ -> {
      use num <- result.try(number.parse_number(s2))
      case num {
        #(Some(n), s3) ->
          Ok(#(
            Some(document.KdlArgument(ty: ty, value: document.KdlNumberValue(n))),
            s3,
          ))
        #(None, _) -> parse_string_entry(s2, ty)
      }
    }
  }
}

fn parse_hash_entry(
  s: Scanner,
  ty: Option(String),
) -> Result(#(Option(KdlEntry), Scanner), KdlError) {
  use raw <- result.try(kstring.parse_raw_string(s))
  case raw {
    #(Some(value), s1) -> finish_string_entry(s1, value, ty)
    #(None, _) -> {
      use kn <- result.try(number.parse_keyword_number(s))
      case kn {
        #(Some(n), s1) ->
          Ok(#(
            Some(document.KdlArgument(ty: ty, value: document.KdlNumberValue(n))),
            s1,
          ))
        #(None, _) ->
          case try_parse_keyword(s) {
            #(Some(value), s1) ->
              Ok(#(Some(document.KdlArgument(ty: ty, value: value)), s1))
            #(None, _) -> Ok(#(None, s))
          }
      }
    }
  }
}

fn parse_string_entry(
  s: Scanner,
  ty: Option(String),
) -> Result(#(Option(KdlEntry), Scanner), KdlError) {
  use parsed <- result.try(kstring.parse_string_if_available(s))
  case parsed {
    #(Some(value), s1) -> finish_string_entry(s1, value, ty)
    #(None, _) -> Ok(#(None, s))
  }
}

fn finish_string_entry(
  s: Scanner,
  value: String,
  ty: Option(String),
) -> Result(#(Option(KdlEntry), Scanner), KdlError) {
  use s1 <- result.try(comment.skip_ws(s))
  case scanner.peek(s1) {
    Some("=") ->
      case ty {
        Some(_) -> Error(scanner.make_error(s1, error.UnexpectedChar("=")))
        None -> {
          let #(_, s2) = scanner.advance(s1)
          use s3 <- result.try(comment.skip_ws(s2))
          use val_ty <- result.try(try_parse_type_annotation(s3))
          let #(vty, s4) = val_ty
          use s5 <- result.try(case vty {
            Some(_) -> skip_type_node_space(s4)
            None -> Ok(s4)
          })
          use val <- result.try(parse_value(s5))
          let #(parsed_value, s6) = val
          Ok(#(
            Some(document.KdlProperty(key: value, ty: vty, value: parsed_value)),
            s6,
          ))
        }
      }
    _ ->
      Ok(#(
        Some(document.KdlArgument(ty: ty, value: document.KdlString(value))),
        s,
      ))
  }
}

fn parse_value(s: Scanner) -> Result(#(KdlValue, Scanner), KdlError) {
  use kn <- result.try(number.parse_keyword_number(s))
  case kn {
    #(Some(n), s1) -> Ok(#(document.KdlNumberValue(n), s1))
    #(None, _) ->
      case try_parse_keyword(s) {
        #(Some(value), s1) -> Ok(#(value, s1))
        #(None, _) -> {
          use num <- result.try(number.parse_number(s))
          case num {
            #(Some(n), s1) -> Ok(#(document.KdlNumberValue(n), s1))
            #(None, _) -> {
              use parsed <- result.try(kstring.parse_string(s))
              let #(value, s1) = parsed
              Ok(#(document.KdlString(value), s1))
            }
          }
        }
      }
  }
}

fn try_parse_keyword(s: Scanner) -> #(Option(KdlValue), Scanner) {
  let candidates = [
    #("#true", document.KdlBool(True)),
    #("#false", document.KdlBool(False)),
    #("#null", document.KdlNull),
  ]
  scanner.try_tokens(s, candidates)
}
