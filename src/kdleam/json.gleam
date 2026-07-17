//// KDL 文書と解析エラーを素朴な JSON 文字列へ変換する。

import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import kdleam/bignum
import kdleam/document.{
  type KdlDocument, type KdlEntry, type KdlNode, type KdlValue, KdlArgument,
  KdlBool, KdlNull, KdlNumberValue, KdlProperty, KdlString,
}
import kdleam/error.{
  type KdlError, BareKeyword, DisallowedCodePoint, InconsistentIndentation,
  InvalidEscape, InvalidNumber, InvalidSlashdash, InvalidUnicodeEscape, KdlError,
  KdlErrorKind, UnclosedBlockComment, UnclosedString, UnexpectedChar,
  UnexpectedEof, UnmatchedBlockCommentEnd,
}
import kdleam/scanner

/// 文書をバックエンドに依存しない素朴な JSON 文字列へ全域で変換する。
pub fn document_to_json(doc: KdlDocument) -> String {
  let nodes =
    document.nodes(doc)
    |> list.map(encode_node)
    |> string.join(",")
  "{\"nodes\":[" <> nodes <> "]}"
}

/// エラーを行、列、タグ、任意の文字を持つ JSON 文字列へ変換する。
pub fn error_to_json(error: KdlError) -> String {
  let KdlError(line: line, col: col, kind: kind) = error
  let KdlErrorKind(tag: tag) = kind
  let #(tag_name, char) = encode_tag(tag)
  "{\"line\":"
  <> int.to_string(line)
  <> ",\"col\":"
  <> int.to_string(col)
  <> ",\"tag\":"
  <> encode_string(tag_name)
  <> ",\"char\":"
  <> char
  <> "}"
}

fn encode_node(node: KdlNode) -> String {
  let name = document.name(node)
  let ty = document.ty(node)
  let entries =
    document.entries(node)
    |> list.map(encode_entry)
    |> string.join(",")
  let children = document.children(node)
  "{\"name\":"
  <> encode_string(name)
  <> ",\"ty\":"
  <> encode_optional_string(ty)
  <> ",\"entries\":["
  <> entries
  <> "],\"children\":"
  <> encode_children(children)
  <> "}"
}

fn encode_children(children: Option(List(KdlNode))) -> String {
  case children {
    None -> "null"
    Some(nodes) ->
      "[" <> { nodes |> list.map(encode_node) |> string.join(",") } <> "]"
  }
}

fn encode_entry(entry: KdlEntry) -> String {
  case entry {
    KdlArgument(ty: ty, value: value) ->
      "{\"kind\":\"argument\",\"ty\":"
      <> encode_optional_string(ty)
      <> ",\"value\":"
      <> encode_value(value)
      <> "}"
    KdlProperty(key: key, ty: ty, value: value) ->
      "{\"kind\":\"property\",\"key\":"
      <> encode_string(key)
      <> ",\"ty\":"
      <> encode_optional_string(ty)
      <> ",\"value\":"
      <> encode_value(value)
      <> "}"
  }
}

fn encode_value(value: KdlValue) -> String {
  case value {
    KdlString(s) -> "{\"kind\":\"string\",\"value\":" <> encode_string(s) <> "}"
    KdlNumberValue(number) -> encode_number(document.number_raw(number))
    KdlBool(b) ->
      "{\"kind\":\"bool\",\"value\":"
      <> case b {
        True -> "true"
        False -> "false"
      }
      <> "}"
    KdlNull -> "{\"kind\":\"null\"}"
  }
}

fn encode_number(raw: String) -> String {
  "{\"kind\":\"number\",\"raw\":"
  <> encode_string(raw)
  <> ",\"decimal\":"
  <> encode_decimal(raw)
  <> "}"
}

fn encode_decimal(raw: String) -> String {
  case decimal_of_raw(raw) {
    Some(decimal) -> encode_string(decimal)
    None -> "null"
  }
}

fn encode_optional_string(value: Option(String)) -> String {
  case value {
    None -> "null"
    Some(s) -> encode_string(s)
  }
}

fn encode_tag(tag: error.KdlErrorTag) -> #(String, String) {
  case tag {
    UnexpectedChar(ch) -> #("UnexpectedChar", encode_string(ch))
    DisallowedCodePoint(ch) -> #("DisallowedCodePoint", encode_string(ch))
    UnexpectedEof -> #("UnexpectedEof", "null")
    InvalidEscape -> #("InvalidEscape", "null")
    InvalidUnicodeEscape -> #("InvalidUnicodeEscape", "null")
    InvalidNumber -> #("InvalidNumber", "null")
    BareKeyword -> #("BareKeyword", "null")
    UnmatchedBlockCommentEnd -> #("UnmatchedBlockCommentEnd", "null")
    UnclosedBlockComment -> #("UnclosedBlockComment", "null")
    UnclosedString -> #("UnclosedString", "null")
    InconsistentIndentation -> #("InconsistentIndentation", "null")
    InvalidSlashdash -> #("InvalidSlashdash", "null")
  }
}

// decimal generation --------------------------------------------------------

// 整数表記の raw から backend 非依存の 10 進文字列を作る。キーワード数値・
// 小数点や指数を含む float・桁列変換に失敗した raw は None を返す。全域である。
//
// 基数プレフィックスを先に剥がし, 10 進の枝でのみ小数点と指数を検査する。
// 16 進の桁 `e`/`E` は指数ではなく正当な桁であり ( KDL v2 の指数表記は
// 10 進のみ ), プレフィックス除去前に raw 全体で `e` を検査すると
// `0xdeadbeef` のような 16 進整数を float と誤判定する。
fn decimal_of_raw(raw: String) -> Option(String) {
  case string.starts_with(raw, "#") {
    True -> None
    False -> {
      let #(sign, rest) = remove_sign(raw)
      let #(base, body) = radix_body(rest)
      case base == 10 && is_float_decimal(body) {
        True -> None
        False ->
          case bignum.base_to_decimal(scanner.clean_underscores(body), base) {
            Ok("0") -> Some("0")
            Ok(decimal) -> Some(sign <> decimal)
            Error(_) -> None
          }
      }
    }
  }
}

fn is_float_decimal(body: String) -> Bool {
  string.contains(body, ".")
  || string.contains(body, "e")
  || string.contains(body, "E")
}

fn remove_sign(raw: String) -> #(String, String) {
  let minus = string.remove_prefix(raw, "-")
  case minus != raw {
    True -> #("-", minus)
    False -> {
      let plus = string.remove_prefix(raw, "+")
      #("", plus)
    }
  }
}

fn radix_body(rest: String) -> #(Int, String) {
  try_radix(rest, scanner.radix_prefixes())
}

fn try_radix(rest: String, prefixes: List(#(String, Int))) -> #(Int, String) {
  case prefixes {
    [] -> #(10, rest)
    [#(prefix, base), ..others] -> {
      let body = string.remove_prefix(rest, prefix)
      case body != rest {
        True -> #(base, body)
        False -> try_radix(rest, others)
      }
    }
  }
}

// RFC 8259 string escape ----------------------------------------------------

fn encode_string(s: String) -> String {
  "\"" <> escape_chars(string.to_utf_codepoints(s), "") <> "\""
}

fn escape_chars(codepoints: List(UtfCodepoint), acc: String) -> String {
  case codepoints {
    [] -> acc
    [cp, ..rest] -> escape_chars(rest, acc <> escape_codepoint(cp))
  }
}

fn escape_codepoint(cp: UtfCodepoint) -> String {
  let i = string.utf_codepoint_to_int(cp)
  case i {
    0x22 -> "\\\""
    0x5C -> "\\\\"
    0x08 -> "\\b"
    0x0C -> "\\f"
    0x0A -> "\\n"
    0x0D -> "\\r"
    0x09 -> "\\t"
    0x2028 -> "\\u2028"
    0x2029 -> "\\u2029"
    _ ->
      case i < 0x20 {
        True -> "\\u" <> hex4(i)
        False -> string.from_utf_codepoints([cp])
      }
  }
}

fn hex4(i: Int) -> String {
  let hex = case int.to_base_string(i, 16) {
    Ok(v) -> string.lowercase(v)
    Error(_) -> "0"
  }
  string.pad_start(hex, 4, "0")
}
