import gleam/option.{None, Some}
import gleam/result
import kdleam/error.{type KdlError}
import kdleam/scanner.{type Scanner}

@internal
pub fn skip_single_line_comment(s: Scanner) -> Result(Scanner, KdlError) {
  case scanner.peek(s) {
    Some(ch) ->
      case scanner.is_newline(ch) {
        True -> Ok(s)
        False -> {
          let #(_, next) = scanner.advance(s)
          skip_single_line_comment(next)
        }
      }
    None -> Ok(s)
  }
}

@internal
pub fn skip_block_comment(s: Scanner) -> Result(Scanner, KdlError) {
  skip_block_comment_depth(s, 1)
}

fn skip_block_comment_depth(
  s: Scanner,
  depth: Int,
) -> Result(Scanner, KdlError) {
  case depth <= 0 {
    True -> Ok(s)
    False ->
      case scanner.peek(s) {
        None -> Error(scanner.make_error(s, error.UnclosedBlockComment))
        Some("/") ->
          case scanner.peek_next(s) {
            Some("*") -> {
              let #(_, s1) = scanner.advance(s)
              let #(_, s2) = scanner.advance(s1)
              skip_block_comment_depth(s2, depth + 1)
            }
            _ -> {
              let #(_, next) = scanner.advance(s)
              skip_block_comment_depth(next, depth)
            }
          }
        Some("*") ->
          case scanner.peek_next(s) {
            Some("/") -> {
              let #(_, s1) = scanner.advance(s)
              let #(_, s2) = scanner.advance(s1)
              skip_block_comment_depth(s2, depth - 1)
            }
            _ -> {
              let #(_, next) = scanner.advance(s)
              skip_block_comment_depth(next, depth)
            }
          }
        Some(_) -> {
          let #(_, next) = scanner.advance(s)
          skip_block_comment_depth(next, depth)
        }
      }
  }
}

@internal
pub fn skip_ws(s: Scanner) -> Result(Scanner, KdlError) {
  case scanner.peek(s) {
    Some(ch) ->
      case scanner.is_unicode_space(ch) {
        True -> {
          let #(_, next) = scanner.advance(s)
          skip_ws(next)
        }
        False ->
          case ch == "*" && scanner.peek_next(s) == Some("/") {
            True -> Error(scanner.make_error(s, error.UnmatchedBlockCommentEnd))
            False ->
              case ch == "/" && scanner.peek_next(s) == Some("*") {
                True -> {
                  let #(_, s1) = scanner.advance(s)
                  let #(_, s2) = scanner.advance(s1)
                  use s3 <- result.try(skip_block_comment(s2))
                  skip_ws(s3)
                }
                False -> Ok(s)
              }
          }
      }
    _ -> Ok(s)
  }
}

@internal
pub fn skip_line_space(s: Scanner) -> Result(Scanner, KdlError) {
  case scanner.peek(s) {
    Some(ch) ->
      case scanner.is_unicode_space(ch) {
        True -> {
          let #(_, next) = scanner.advance(s)
          skip_line_space(next)
        }
        False ->
          case ch == "*" && scanner.peek_next(s) == Some("/") {
            True -> Error(scanner.make_error(s, error.UnmatchedBlockCommentEnd))
            False -> skip_line_space_checked(s, ch)
          }
      }
    _ -> Ok(s)
  }
}

fn skip_line_space_checked(
  s: Scanner,
  ch: String,
) -> Result(Scanner, KdlError) {
  case scanner.is_newline(ch) {
    True -> {
      let #(_, next) = scanner.consume_newline(s)
      skip_line_space(next)
    }
    False ->
      case ch == "/" && scanner.peek_next(s) == Some("/") {
        True -> {
          let #(_, s1) = scanner.advance(s)
          let #(_, s2) = scanner.advance(s1)
          use s3 <- result.try(skip_single_line_comment(s2))
          let #(_, s4) = scanner.consume_newline(s3)
          skip_line_space(s4)
        }
        False ->
          case ch == "/" && scanner.peek_next(s) == Some("*") {
            True -> {
              let #(_, s1) = scanner.advance(s)
              let #(_, s2) = scanner.advance(s1)
              use s3 <- result.try(skip_block_comment(s2))
              skip_line_space(s3)
            }
            False ->
              case ch == "\\" {
                True -> {
                  use esc <- result.try(try_skip_escline(s))
                  case esc {
                    #(True, next) -> skip_line_space(next)
                    #(False, _) -> Ok(s)
                  }
                }
                False -> Ok(s)
              }
          }
      }
  }
}

@internal
pub fn skip_node_space(s: Scanner) -> Result(#(Bool, Scanner), KdlError) {
  let start = s.pos
  use after_ws <- result.try(skip_ws(s))
  let had_ws = after_ws.pos != start
  use result <- result.try(skip_esclines(after_ws, False))
  let #(had_escline, final) = result
  Ok(#(had_ws || had_escline, final))
}

fn skip_esclines(s: Scanner, had: Bool) -> Result(#(Bool, Scanner), KdlError) {
  use result <- result.try(try_skip_escline(s))
  case result {
    #(True, next) -> {
      use after_ws <- result.try(skip_ws(next))
      skip_esclines(after_ws, True)
    }
    #(False, _) -> Ok(#(had, s))
  }
}

fn try_skip_escline(s: Scanner) -> Result(#(Bool, Scanner), KdlError) {
  case scanner.peek(s) {
    Some("\\") -> {
      let #(_, s1) = scanner.advance(s)
      use s2 <- result.try(skip_ws(s1))
      case scanner.peek(s2) {
        Some("/") ->
          case scanner.peek_next(s2) {
            Some("/") -> {
              let #(_, s3) = scanner.advance(s2)
              let #(_, s4) = scanner.advance(s3)
              use s5 <- result.try(skip_single_line_comment(s4))
              let #(_, s6) = scanner.consume_newline(s5)
              Ok(#(True, s6))
            }
            _ -> Ok(#(False, s))
          }
        Some(ch) ->
          case scanner.is_newline(ch) {
            True -> {
              let #(_, s3) = scanner.consume_newline(s2)
              Ok(#(True, s3))
            }
            False -> Ok(#(False, s))
          }
        None -> Ok(#(True, s2))
      }
    }
    _ -> Ok(#(False, s))
  }
}
