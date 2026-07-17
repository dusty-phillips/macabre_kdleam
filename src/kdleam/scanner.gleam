import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import kdleam/error.{type KdlError, type KdlErrorTag}

@internal
pub type Scanner {
  Scanner(input: String, chars: List(String), pos: Int, line: Int, col: Int)
}

@internal
pub type StringKind {
  Quoted
  Raw
}

@internal
pub type LineForm {
  SingleLine
  Multiline
}

@internal
pub type NodeContext {
  TopLevel
  InChildren
}

@internal
pub fn new(input: String) -> Scanner {
  Scanner(
    input: input,
    chars: string.to_graphemes(input),
    pos: 0,
    line: 1,
    col: 1,
  )
}

@internal
pub fn peek(s: Scanner) -> Option(String) {
  at(s.chars, s.pos)
}

@internal
pub fn peek_next(s: Scanner) -> Option(String) {
  at(s.chars, s.pos + 1)
}

@internal
pub fn is_eof(s: Scanner) -> Bool {
  s.pos >= list.length(s.chars)
}

@internal
pub fn position(s: Scanner) -> #(Int, Int) {
  #(s.line, s.col)
}

@internal
pub fn make_error(s: Scanner, tag: KdlErrorTag) -> KdlError {
  error.make(s.line, s.col, tag)
}

@internal
pub fn advance(s: Scanner) -> #(Option(String), Scanner) {
  case peek(s) {
    None -> #(None, s)
    Some(ch) -> {
      let next_pos = s.pos + 1
      case is_newline(ch) {
        True -> #(
          Some(ch),
          Scanner(..s, pos: next_pos, line: s.line + 1, col: 1),
        )
        False -> #(Some(ch), Scanner(..s, pos: next_pos, col: s.col + 1))
      }
    }
  }
}

@internal
pub fn expect(s: Scanner, expected: String) -> Result(Scanner, KdlError) {
  case peek(s) {
    Some(ch) if ch == expected -> {
      let #(_, next) = advance(s)
      Ok(next)
    }
    Some(ch) -> Error(make_error(s, error.UnexpectedChar(ch)))
    None -> Error(make_error(s, error.UnexpectedEof))
  }
}

@internal
pub fn consume_newline(s: Scanner) -> #(Bool, Scanner) {
  case peek(s) {
    Some(ch) ->
      case is_newline(ch) {
        True -> {
          let was_cr = ch == "\r"
          let #(_, after_first) = advance(s)
          case was_cr, peek(after_first) {
            True, Some("\n") -> #(
              True,
              Scanner(..after_first, pos: after_first.pos + 1, col: 1),
            )
            _, _ -> #(True, after_first)
          }
        }
        False -> #(False, s)
      }
    _ -> #(False, s)
  }
}

@internal
pub fn skip_bom(s: Scanner) -> Scanner {
  case peek(s) {
    Some("\u{FEFF}") -> Scanner(..s, pos: s.pos + 1, col: 1)
    _ -> s
  }
}

@internal
pub fn consume_token(s: Scanner, token: String) -> #(Bool, Scanner) {
  consume_token_chars(s, string.to_graphemes(token))
}

fn consume_token_chars(s: Scanner, chars: List(String)) -> #(Bool, Scanner) {
  case chars {
    [] -> #(True, s)
    [ch, ..rest] ->
      case peek(s) {
        Some(g) if g == ch -> {
          let #(_, next) = advance(s)
          consume_token_chars(next, rest)
        }
        _ -> #(False, s)
      }
  }
}

@internal
pub fn radix_prefixes() -> List(#(String, Int)) {
  [
    #("0x", 16),
    #("0X", 16),
    #("0o", 8),
    #("0O", 8),
    #("0b", 2),
    #("0B", 2),
  ]
}

@internal
pub fn radix_of_marker(ch: String) -> Option(Int) {
  radix_of_marker_loop(ch, radix_prefixes())
}

fn radix_of_marker_loop(
  ch: String,
  prefixes: List(#(String, Int)),
) -> Option(Int) {
  case prefixes {
    [] -> None
    [#(prefix, base), ..rest] ->
      case at(string.to_graphemes(prefix), 1) == Some(ch) {
        True -> Some(base)
        False -> radix_of_marker_loop(ch, rest)
      }
  }
}

@internal
pub fn try_tokens(
  s: Scanner,
  candidates: List(#(String, a)),
) -> #(Option(a), Scanner) {
  case candidates {
    [] -> #(None, s)
    [#(token, value), ..rest] -> {
      let #(ok, next) = consume_token(s, token)
      case ok {
        True -> #(Some(value), next)
        False -> try_tokens(s, rest)
      }
    }
  }
}

@internal
pub fn at(chars: List(String), index: Int) -> Option(String) {
  case chars, index {
    [], _ -> None
    [ch, ..], 0 -> Some(ch)
    [_, ..rest], n if n > 0 -> at(rest, n - 1)
    _, _ -> None
  }
}

@internal
pub fn is_ascii_digit(ch: String) -> Bool {
  let i = codepoint(ch)
  i >= 48 && i <= 57
}

@internal
pub fn is_hex_digit(ch: String) -> Bool {
  let i = codepoint(ch)
  is_ascii_digit(ch) || { i >= 65 && i <= 70 } || { i >= 97 && i <= 102 }
}

@internal
pub fn is_unicode_space(ch: String) -> Bool {
  let i = codepoint(ch)
  ch == "\t"
  || ch == " "
  || i == 0x00A0
  || i == 0x1680
  || { i >= 0x2000 && i <= 0x200A }
  || i == 0x202F
  || i == 0x205F
  || i == 0x3000
}

@internal
pub fn is_newline(ch: String) -> Bool {
  ch == "\n"
  || ch == "\r"
  || ch == "\r\n"
  || codepoint(ch) == 0x85
  || codepoint(ch) == 0x0B
  || codepoint(ch) == 0x0C
  || codepoint(ch) == 0x2028
  || codepoint(ch) == 0x2029
}

@internal
pub fn is_disallowed(ch: String) -> Bool {
  let i = codepoint(ch)
  { i >= 0 && i <= 8 }
  || { i >= 0x0E && i <= 0x1F }
  || i == 0x7F
  || { i >= 0x200E && i <= 0x200F }
  || { i >= 0x202A && i <= 0x202E }
  || { i >= 0x2066 && i <= 0x2069 }
  || i == 0xFEFF
}

@internal
pub fn reserved_keywords() -> List(String) {
  ["true", "false", "null", "inf", "-inf", "nan"]
}

@internal
pub fn is_reserved_keyword(value: String) -> Bool {
  list.contains(reserved_keywords(), value)
}

@internal
pub fn can_be_bare(value: String) -> Bool {
  case string.to_graphemes(value) {
    [] -> False
    [first, ..rest] -> {
      let all_ident = list.all([first, ..rest], is_identifier_char)
      let first_digit = is_ascii_digit(first)
      all_ident
      && !is_reserved_keyword(value)
      && !first_digit
      && !starts_like_signed_number(value, first)
    }
  }
}

fn starts_like_signed_number(value: String, first: String) -> Bool {
  case first == "+" || first == "-" {
    False -> False
    True ->
      case string.to_graphemes(value) {
        [_, second, ..] ->
          case is_ascii_digit(second) {
            True -> True
            False ->
              case second == "." {
                True ->
                  case string.to_graphemes(value) {
                    [_, ".", third, ..] -> is_ascii_digit(third)
                    _ -> False
                  }
                False -> False
              }
          }
        _ -> False
      }
  }
}

@internal
pub fn is_identifier_char(ch: String) -> Bool {
  !is_unicode_space(ch)
  && !is_newline(ch)
  && !is_disallowed(ch)
  && !list.contains(
    ["\\", "/", "(", ")", "{", "}", ";", "[", "]", "\"", "#", "="],
    ch,
  )
}

@internal
pub fn codepoint(ch: String) -> Int {
  case string.to_utf_codepoints(ch) {
    [cp, ..] -> string.utf_codepoint_to_int(cp)
    [] -> 0
  }
}

@internal
pub fn join(chars: List(String)) -> String {
  string.join(chars, "")
}

@internal
pub fn repeat(s: String, n: Int) -> String {
  case n <= 0 {
    True -> ""
    False -> s <> repeat(s, n - 1)
  }
}

@internal
pub fn clean_underscores(raw: String) -> String {
  raw |> string.replace("_", with: "")
}

@internal
pub fn to_upper_hex(i: Int) -> String {
  case int.to_base_string(i, 16) {
    Ok(value) -> string.uppercase(value)
    Error(_) -> ""
  }
}
