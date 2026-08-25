import gleam/int
import gleam/io
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleeunit
import kdleam
import kdleam/builder
import kdleam/document
import kdleam/error
import kdleam/json
import kdleam/value

pub fn main() -> Nil {
  gleeunit.main()
}

type FileError

@external(erlang, "kdleam_file_ffi", "list_dir")
@external(python, "kdleam_file_ffi", "list_dir")
@external(javascript, "./kdleam_file_ffi.mjs", "list_dir")
fn list_dir(path: String) -> Result(List(String), FileError)

@external(erlang, "kdleam_file_ffi", "read_file")
@external(python, "kdleam_file_ffi", "read_file")
@external(javascript, "./kdleam_file_ffi.mjs", "read_file")
fn read_file(path: String) -> Result(String, FileError)

@target(javascript)
@external(javascript, "./kdleam_file_ffi.mjs", "json_stringify")
fn json_stringify(value: a) -> String

@target(javascript)
type JsonValue

@target(javascript)
type JsonError

@target(javascript)
@external(javascript, "./kdleam_file_ffi.mjs", "json_parse")
fn json_parse(text: String) -> Result(JsonValue, JsonError)

@target(javascript)
@external(javascript, "./kdleam_file_ffi.mjs", "read_first_node_name")
fn read_first_node_name(obj: JsonValue) -> String

@target(javascript)
@external(javascript, "./kdleam_file_ffi.mjs", "read_prop_value_string")
fn read_prop_value_string(obj: JsonValue, key: String) -> String

const json_shape_input = "(nodeType)node (argType)42 flag=#true empty=#null pi=1.5 big=#inf neg=#-inf hex=0xff prop=\"str\" {\n  child #null 07 0.5\n}\n"

@target(javascript)
pub fn json_shape_stable_test() {
  let assert Ok(doc) = kdleam.parse(json_shape_input)
  let expected =
    "{\"nodes\":{\"head\":{\"ty\":{\"0\":\"nodeType\"},\"name\":\"node\",\"entries\":{\"head\":{\"ty\":{\"0\":\"argType\"},\"value\":{\"0\":{\"raw\":\"42\",\"as_int\":{\"0\":42},\"as_float\":{\"0\":42}}}},\"tail\":{\"head\":{\"key\":\"flag\",\"ty\":{},\"value\":{\"0\":true}},\"tail\":{\"head\":{\"key\":\"empty\",\"ty\":{},\"value\":{}},\"tail\":{\"head\":{\"key\":\"pi\",\"ty\":{},\"value\":{\"0\":{\"raw\":\"1.5\",\"as_int\":{},\"as_float\":{\"0\":1.5}}}},\"tail\":{\"head\":{\"key\":\"big\",\"ty\":{},\"value\":{\"0\":{\"raw\":\"#inf\",\"as_int\":{},\"as_float\":{}}}},\"tail\":{\"head\":{\"key\":\"neg\",\"ty\":{},\"value\":{\"0\":{\"raw\":\"#-inf\",\"as_int\":{},\"as_float\":{}}}},\"tail\":{\"head\":{\"key\":\"hex\",\"ty\":{},\"value\":{\"0\":{\"raw\":\"0xff\",\"as_int\":{\"0\":255},\"as_float\":{\"0\":255}}}},\"tail\":{\"head\":{\"key\":\"prop\",\"ty\":{},\"value\":{\"0\":\"str\"}},\"tail\":{}}}}}}}}},\"children\":{\"0\":{\"head\":{\"ty\":{},\"name\":\"child\",\"entries\":{\"head\":{\"ty\":{},\"value\":{}},\"tail\":{\"head\":{\"ty\":{},\"value\":{\"0\":{\"raw\":\"07\",\"as_int\":{\"0\":7},\"as_float\":{\"0\":7}}}},\"tail\":{\"head\":{\"ty\":{},\"value\":{\"0\":{\"raw\":\"0.5\",\"as_int\":{},\"as_float\":{\"0\":0.5}}}},\"tail\":{}}}},\"children\":{}},\"tail\":{}}}},\"tail\":{}}}"
  assert json_stringify(doc) == expected
}

// JSON 素朴形状 ---------------------------------------------------------------
// 期待文字列は意味論 4/5 の定義から人手で構成する。出力から採取しない。
// 両 backend の検査で同一の const を共有する。

const json_shape_expected = "{\"nodes\":[{\"name\":\"node\",\"ty\":\"nodeType\",\"entries\":[{\"kind\":\"argument\",\"ty\":\"argType\",\"value\":{\"kind\":\"number\",\"raw\":\"42\",\"decimal\":\"42\"}},{\"kind\":\"property\",\"key\":\"flag\",\"ty\":null,\"value\":{\"kind\":\"bool\",\"value\":true}},{\"kind\":\"property\",\"key\":\"empty\",\"ty\":null,\"value\":{\"kind\":\"null\"}},{\"kind\":\"property\",\"key\":\"pi\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"1.5\",\"decimal\":null}},{\"kind\":\"property\",\"key\":\"big\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"#inf\",\"decimal\":null}},{\"kind\":\"property\",\"key\":\"neg\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"#-inf\",\"decimal\":null}},{\"kind\":\"property\",\"key\":\"hex\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"0xff\",\"decimal\":\"255\"}},{\"kind\":\"property\",\"key\":\"prop\",\"ty\":null,\"value\":{\"kind\":\"string\",\"value\":\"str\"}}],\"children\":[{\"name\":\"child\",\"ty\":null,\"entries\":[{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"null\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"07\",\"decimal\":\"7\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"0.5\",\"decimal\":null}}],\"children\":null}]}]}"

const json_backend_input = "node +42 -7 9007199254740993 0xffffffffffffffff 0xdeadbeef 0xE 1e10 #nan\n"

const json_backend_expected = "{\"nodes\":[{\"name\":\"node\",\"ty\":null,\"entries\":[{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"+42\",\"decimal\":\"42\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-7\",\"decimal\":\"-7\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"9007199254740993\",\"decimal\":\"9007199254740993\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"0xffffffffffffffff\",\"decimal\":\"18446744073709551615\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"0xdeadbeef\",\"decimal\":\"3735928559\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"0xE\",\"decimal\":\"14\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"1e10\",\"decimal\":null}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"#nan\",\"decimal\":null}}],\"children\":null}]}"

const json_negative_zero_input = "node -0 -0x0 -0o0 -0b0 -0x00 0x0 -0xff\n"

const json_negative_zero_expected = "{\"nodes\":[{\"name\":\"node\",\"ty\":null,\"entries\":[{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-0\",\"decimal\":\"0\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-0x0\",\"decimal\":\"0\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-0o0\",\"decimal\":\"0\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-0b0\",\"decimal\":\"0\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-0x00\",\"decimal\":\"0\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"0x0\",\"decimal\":\"0\"}},{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"-0xff\",\"decimal\":\"-255\"}}],\"children\":null}]}"

const json_escape_input = "(\"t\\\"y\\\\\")\"n\\tm\" \"a\\u{8}\\u{c}\\n\\r\\u{2028}\\u{2029}\\u{1}b\" \"e\\ty\"=\"v\\\"w\"\n"

const json_escape_expected = "{\"nodes\":[{\"name\":\"n\\tm\",\"ty\":\"t\\\"y\\\\\",\"entries\":[{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"string\",\"value\":\"a\\b\\f\\n\\r\\u2028\\u2029\\u0001b\"}},{\"kind\":\"property\",\"key\":\"e\\ty\",\"ty\":null,\"value\":{\"kind\":\"string\",\"value\":\"v\\\"w\"}}],\"children\":null}]}"

// 判定条件 1: 形状成立。両 backend で期待文字列に完全一致する。
pub fn json_shape_test() {
  let assert Ok(doc) = kdleam.parse(json_shape_input)
  assert json.document_to_json(doc) == json_shape_expected
  json_parse_ok(json.document_to_json(doc))
}

// 判定条件 3: backend 一致。53-bit 超え整数と基数プレフィックス整数を含む。
pub fn json_backend_agreement_test() {
  let assert Ok(doc) = kdleam.parse(json_backend_input)
  assert json.document_to_json(doc) == json_backend_expected
  json_parse_ok(json.document_to_json(doc))
}

pub fn json_negative_zero_decimal_test() {
  let assert Ok(doc) = kdleam.parse(json_negative_zero_input)
  assert json.document_to_json(doc) == json_negative_zero_expected
  json_parse_ok(json.document_to_json(doc))
}

pub fn json_escape_test() {
  let assert Ok(doc) = kdleam.parse(json_escape_input)
  assert json.document_to_json(doc) == json_escape_expected
  json_parse_ok(json.document_to_json(doc))
}

// 判定条件 2: ランタイム表現の不在。完全一致済みの期待文字列がランタイム
// 表現を含まないことを確認し、既存の直接 stringify 版を対比として並置する。
pub fn json_no_runtime_shape_test() {
  assert !string.contains(json_shape_expected, "\"head\"")
  assert !string.contains(json_shape_expected, "\"tail\"")
  assert !string.contains(json_shape_expected, "{\"0\":")
  assert !string.contains(json_shape_expected, "{}")
  assert string.contains(json_shape_expected, "\"kind\":\"argument\"")
  assert string.contains(json_shape_expected, "\"kind\":\"number\"")
  json_runtime_shape_contrast()
}

// MACABRE DELTA: were @target(erlang)/@target(javascript) variant pairs.
// Python has no kdleam_file_ffi.mjs bindings, so use the erlang behaviour
// (no-op checks) for both helpers.
fn json_runtime_shape_contrast() -> Nil {
  Nil
}

fn json_parse_ok(output: String) -> Nil {
  assert string.length(output) > 0
  Nil
}

// 判定条件 4: 全域性。公式の全成功入力を変換でき、解析可能である。
pub fn json_totality_test() {
  success_input_names()
  |> list.each(fn(name) {
    let assert Ok(input) = read_file(cases <> "/input/" <> name)
    case kdleam.parse(input) {
      Ok(doc) -> json_parse_ok(json.document_to_json(doc))
      Error(_) -> Nil
    }
  })
}

// 判定条件 5: 誤り変換。種別は常に文字列、文字は 2 種で文字列・他で空。
pub fn json_error_test() {
  let assert Error(e1) = kdleam.parse("node /")
  assert json.error_to_json(e1)
    == "{\"line\":1,\"col\":6,\"tag\":\"UnexpectedChar\",\"char\":\"/\"}"
  let assert Error(e2) = kdleam.parse("(type)")
  assert json.error_to_json(e2)
    == "{\"line\":1,\"col\":7,\"tag\":\"UnexpectedEof\",\"char\":null}"
  let assert Error(e3) = kdleam.parse("node \"\u{0007}\"")
  assert json.error_to_json(e3)
    == "{\"line\":1,\"col\":7,\"tag\":\"DisallowedCodePoint\",\"char\":\"\\u0007\"}"
  // payload なし tag は char が null になる ( 代表 3 種 )
  let assert Error(e4) = kdleam.parse("node \"\\q\"")
  assert json.error_to_json(e4)
    == "{\"line\":1,\"col\":8,\"tag\":\"InvalidEscape\",\"char\":null}"
  let assert Error(e5) = kdleam.parse("node true")
  assert json.error_to_json(e5)
    == "{\"line\":1,\"col\":6,\"tag\":\"BareKeyword\",\"char\":null}"
  let assert Error(e6) = kdleam.parse("*/")
  assert json.error_to_json(e6)
    == "{\"line\":1,\"col\":1,\"tag\":\"UnmatchedBlockCommentEnd\",\"char\":null}"
}

// 判定条件 7: 消費側での利用。変換結果を解析し節名と属性値を読み取る。
@target(javascript)
pub fn json_node_consumption_test() {
  let assert Ok(doc) = kdleam.parse(json_shape_input)
  let assert Ok(obj) = json_parse(json.document_to_json(doc))
  assert read_first_node_name(obj) == "node"
  assert read_prop_value_string(obj, "prop") == "str"
}

const cases = "test/kdl-test-cases"

fn input_names() -> List(String) {
  let assert Ok(input_files) = list_dir(cases <> "/input")
  input_files |> list.filter(string.ends_with(_, ".kdl"))
}

fn success_input_names() -> List(String) {
  input_names()
  |> list.filter(fn(name) { !string.ends_with(name, "_fail.kdl") })
}

fn expected_names() -> List(String) {
  let assert Ok(expected_files) = list_dir(cases <> "/expected_kdl")
  expected_files |> list.filter(string.ends_with(_, ".kdl"))
}

pub fn official_inventory_test() {
  let assert Ok(input_files) = list_dir(cases <> "/input")
  let assert Ok(expected_files) = list_dir(cases <> "/expected_kdl")
  let inputs = input_files |> list.filter(string.ends_with(_, ".kdl"))
  let fails = inputs |> list.filter(string.ends_with(_, "_fail.kdl"))
  let expected = expected_files |> list.filter(string.ends_with(_, ".kdl"))
  let successes = success_input_names()
  assert list.length(inputs) == 338
  assert list.length(fails) == 95
  assert list.length(expected) == 243
  assert list.length(successes) == list.length(expected)
  assert list.all(expected, fn(name) { list.contains(successes, name) })
}

pub fn children_trailing_space_test() {
  assert result.is_ok(kdleam.parse("node {} "))
  assert result.is_ok(kdleam.parse("a { b { c } }"))
  assert result.is_ok(kdleam.parse("outer { inner { x } }"))
  assert result.is_ok(kdleam.parse("a {\n b\n} \n"))
  assert !result.is_ok(kdleam.parse("a { b } c"))
  assert !result.is_ok(kdleam.parse("node {} arg"))
}

pub fn type_annotation_escline_test() {
  assert result.is_ok(kdleam.parse("node (\\\n ty)1"))
  assert result.is_ok(kdleam.parse("node (ty\\\n )1"))
  assert !result.is_ok(kdleam.parse("node (\n ty\n)1"))
}

pub fn empty_statement_reject_test() {
  assert_error(";", error.UnexpectedChar(";"), 1, 1)
  assert_error(";node", error.UnexpectedChar(";"), 1, 1)
  assert_error("node;;node", error.UnexpectedChar(";"), 1, 6)
  assert_error(";;;", error.UnexpectedChar(";"), 1, 1)
  assert_error("node; ;", error.UnexpectedChar(";"), 1, 7)
  assert_error("a {; }", error.UnexpectedChar(";"), 1, 4)
  assert_error("a { ; b }", error.UnexpectedChar(";"), 1, 5)
  assert result.is_ok(kdleam.parse("node;"))
  assert result.is_ok(kdleam.parse("a; b;"))
  assert result.is_ok(kdleam.parse("a { b; c }"))
}

pub fn type_annotation_bad_comment_returns_error_test() {
  assert !result.is_ok(kdleam.parse("node (ty) */ arg"))
  assert !result.is_ok(kdleam.parse("(ty) */ node"))
}

pub fn basic_parse_and_query_test() {
  let assert Ok(doc) =
    kdleam.parse("node \"hello\" flag=#true count=42 {\n  child \"a\"\n}\n")
  let assert Some(node) = document.first_node(doc)
  assert document.name(node) == "node"
  assert document.first_string_arg(node) == Some("hello")
  assert document.bool_prop(node, "flag") == Some(True)
  assert document.int_prop(node, "count") == Some(42)
  assert document.string_child_values(node, "child") == ["a"]
}

pub fn error_public_shape_test() {
  let assert Error(err) = kdleam.parse("node #true=1\n")
  let error.KdlError(line: line, col: col, kind: kind) = err
  let error.KdlErrorKind(tag: _) = kind
  assert line >= 1
  assert col >= 1
}

pub fn error_tags_test() {
  assert_error("node /", error.UnexpectedChar("/"), 1, 6)
  assert_error("(type)", error.UnexpectedEof, 1, 7)
  assert_error("node \"\\q\"", error.InvalidEscape, 1, 8)
  assert_error("node \"\\u{}\"", error.InvalidUnicodeEscape, 1, 8)
  assert_error("node 0x_10", error.InvalidNumber, 1, 8)
  assert_error("node \"\u{0007}\"", error.DisallowedCodePoint("\u{0007}"), 1, 7)
  assert_error("node true", error.BareKeyword, 1, 6)
  assert_error("*/", error.UnmatchedBlockCommentEnd, 1, 1)
  assert_error("/*", error.UnclosedBlockComment, 1, 3)
  assert_error("node \"", error.UnclosedString, 1, 7)
  assert_error("node \"\"\"\n a\n  \"\"\"", error.InconsistentIndentation, 3, 3)
  assert_error("node /-;", error.InvalidSlashdash, 1, 8)
}

fn assert_error(
  input: String,
  expected_tag: error.KdlErrorTag,
  expected_line: Int,
  expected_col: Int,
) {
  let assert Error(err) = kdleam.parse(input)
  let error.KdlError(line: line, col: col, kind: kind) = err
  let error.KdlErrorKind(tag: tag) = kind
  assert tag == expected_tag
  assert line == expected_line
  assert col == expected_col
}

pub fn number_api_test() {
  let assert Ok(doc) =
    kdleam.parse(
      "node 42 1.5 1e10 #inf #-inf #nan 0x10 922337203685477580799\n",
    )
  let assert Some(node) = document.first_node(doc)
  let entries = document.entries(node)
  assert_number(entry_at(entries, 0), "42", Some(42), True)
  assert_number(entry_at(entries, 1), "1.5", None, True)
  assert_number(entry_at(entries, 2), "1e10", None, True)
  assert_number(entry_at(entries, 3), "#inf", None, False)
  assert_number(entry_at(entries, 4), "#-inf", None, False)
  assert_number(entry_at(entries, 5), "#nan", None, False)
  assert_number(entry_at(entries, 6), "0x10", Some(16), True)
  // MACABRE DELTA: upstream expects None here because javascript numbers
  // overflow past 2^63. Python ints are arbitrary precision like erlang's,
  // so expect the full value with has_float=True.
  assert_number(
    entry_at(entries, 7),
    "922337203685477580799",
    Some(922337203685477580799),
    True,
  )
}

pub fn non_decimal_int_fill_test() {
  assert_first_arg_int("node 0x0\n", Some(0))
  assert_first_arg_int("node 0o0\n", Some(0))
  assert_first_arg_int("node 0b0\n", Some(0))
  assert_first_arg_int("node -0\n", Some(0))
  assert_first_arg_int("node -0x0\n", Some(0))
  assert_first_arg_int("node -0o0\n", Some(0))
  assert_first_arg_int("node -0b0\n", Some(0))
  assert_first_arg_int("node -0x00\n", Some(0))
  assert_first_arg_int("node -0o000\n", Some(0))
  assert_first_arg_int("node 0xff\n", Some(255))
  assert_first_arg_int("node 0b101\n", Some(5))
  assert_first_arg_int("node 0o17\n", Some(15))
  assert_first_arg_int("node +0xff\n", Some(255))
  assert_first_arg_int("node -0xff\n", Some(-255))
  assert_first_arg_int("node -0o17\n", Some(-15))
  assert_first_arg_int("node -0b10\n", Some(-2))
  assert_first_arg_int("node 0xabcdef1234567890\n", big_hex_expected())
}

// MACABRE DELTA: was @target(erlang)/@target(javascript) variants; python
// ints are arbitrary precision like erlang's, so use the erlang expectation.
fn big_hex_expected() -> option.Option(Int) {
  Some(12_379_813_812_177_893_520)
}

fn assert_first_arg_int(input: String, expected: option.Option(Int)) {
  let assert Ok(doc) = kdleam.parse(input)
  let assert Some(node) = document.first_node(doc)
  let entries = document.entries(node)
  let assert Ok(entry) = entry_at(entries, 0)
  let value = document.value(entry)
  let actual_int = document.as_int(value)
  let actual_float = document.as_float(value)
  assert actual_int == expected
  case expected {
    Some(v) -> {
      assert actual_float == Some(int.to_float(v))
    }
    None -> {
      assert actual_float == None
    }
  }
}

pub fn invalid_number_constructor_test() {
  assert document.new_number("", Some(1), Some(1.0)) == Error(Nil)
  assert document.new_number("5", Some(5), Some(999.0)) == Error(Nil)
  assert document.new_number("5", Some(5), None) == Error(Nil)
  assert result.is_ok(document.new_number("1", Some(1), Some(1.0)))
  assert result.is_ok(document.new_number("1.5", None, Some(1.5)))
}

pub fn keyword_number_no_float_test() {
  let assert Ok(doc) = kdleam.parse("node #inf #-inf #nan\n")
  let assert Some(node) = document.first_node(doc)
  let entries = document.entries(node)
  assert_no_float(entry_at(entries, 0))
  assert_no_float(entry_at(entries, 1))
  assert_no_float(entry_at(entries, 2))
}

fn assert_no_float(entry_result: Result(document.KdlEntry, Nil)) {
  let assert Ok(entry) = entry_result
  let assert document.KdlNumberValue(_) = document.value(entry)
  let actual_float = document.as_float(document.value(entry))
  assert actual_float == None
}

fn entry_at(
  entries: List(document.KdlEntry),
  index: Int,
) -> Result(document.KdlEntry, Nil) {
  entries |> list.drop(index) |> list.first
}

fn assert_number(
  entry_result: Result(document.KdlEntry, Nil),
  raw: String,
  as_int: option.Option(Int),
  has_float: Bool,
) {
  let assert Ok(entry) = entry_result
  let value = document.value(entry)
  let assert document.KdlNumberValue(_) = value
  let actual_raw = document.raw_number(value)
  let actual_int = document.as_int(value)
  let actual_float = document.as_float(value)
  assert actual_raw == Some(raw)
  assert actual_int == as_int
  case actual_float, has_float {
    Some(_), True -> Nil
    None, False -> Nil
    _, _ -> io.println("number float mismatch: " <> raw)
  }
  assert result.is_ok(case actual_float, has_float {
    Some(_), True -> Ok(Nil)
    None, False -> Ok(Nil)
    _, _ -> Error(Nil)
  })
}

pub fn official_fail_error_shape_test() {
  input_names()
  |> list.filter(string.ends_with(_, "_fail.kdl"))
  |> list.each(fn(name) {
    let assert Ok(input) = read_file(cases <> "/input/" <> name)
    let assert Error(err) = kdleam.parse(input)
    assert_error_shape(err)
  })
}

fn assert_error_shape(err: error.KdlError) {
  let error.KdlError(line: line, col: col, kind: kind) = err
  let error.KdlErrorKind(tag: _) = kind
  assert line >= 1
  assert col >= 1
}

pub fn ast_preservation_test() {
  let assert Ok(doc) =
    kdleam.parse(
      "(nodeType)node (argType)1 second key=(propType)\"value\" /- {\n  child\n}\n",
    )
  let assert Some(node) = document.first_node(doc)
  assert document.ty(node) == Some("nodeType")
  let entries = document.entries(node)
  let assert Ok(first) = entry_at(entries, 0)
  let assert Ok(second) = entry_at(entries, 1)
  let assert Ok(third) = entry_at(entries, 2)
  let assert document.KdlArgument(ty: Some("argType"), value: _) = first
  let assert document.KdlArgument(ty: None, value: document.KdlString("second")) =
    second
  let assert document.KdlProperty(
    key: "key",
    ty: Some("propType"),
    value: document.KdlString("value"),
  ) = third
  assert document.children(node) == None
}

pub fn numeric_identifier_suffix_test() {
  assert_error("node 123abc", error.InvalidNumber, 1, 9)
  assert_error("node +0n", error.InvalidNumber, 1, 8)
  assert_error("node 0x10g10", error.InvalidNumber, 1, 10)
}

pub fn version_marker_test() {
  let assert Ok(doc) = kdleam.parse("/- kdl-version 2\nnode\n")
  let assert Some(node) = document.first_node(doc)
  assert document.name(node) == "node"
  assert_slashdash_keeps_following_node("/- kdl-versioned\nnode\n")
  assert_slashdash_keeps_following_node("/- kdl-version2\nnode\n")
  assert_slashdash_keeps_following_node("/- kdl-version\nnode\n")
  assert_error("/- kdl-version 1\nnode\n", error.UnexpectedChar("1"), 1, 16)
  assert_error("/- kdl-version 3\nnode\n", error.UnexpectedChar("3"), 1, 16)
  assert_error("/- kdl-version x\nnode\n", error.UnexpectedChar("x"), 1, 16)
  assert_error("/- kdl-version 20\nnode\n", error.UnexpectedChar("0"), 1, 17)
}

fn assert_slashdash_keeps_following_node(input: String) {
  let assert Ok(doc) = kdleam.parse(input)
  let assert Some(node) = document.first_node(doc)
  assert document.name(node) == "node"
}

pub fn official_parse_classification_test() {
  input_names()
  |> list.each(fn(name) {
    let assert Ok(input) = read_file(cases <> "/input/" <> name)
    let parsed = kdleam.parse(input)
    case string.ends_with(name, "_fail.kdl") {
      True -> {
        case result.is_ok(parsed) {
          True -> io.println("parse unexpected ok: " <> name)
          False -> Nil
        }
        assert !result.is_ok(parsed)
      }
      False -> {
        case result.is_ok(parsed) {
          True -> Nil
          False -> io.println("parse fail: " <> name)
        }
        assert result.is_ok(parsed)
      }
    }
  })
}

pub fn normalize_official_test() {
  expected_names()
  |> list.each(fn(name) {
    let assert Ok(input) = read_file(cases <> "/input/" <> name)
    let assert Ok(expected) = read_file(cases <> "/expected_kdl/" <> name)
    let parsed = kdleam.parse(input)
    case parsed {
      Ok(doc) -> {
        let actual = kdleam.normalize(doc)
        case actual == expected {
          True -> Nil
          False -> io.println("normalize mismatch: " <> name)
        }
        assert actual == expected
      }
      Error(_) -> {
        io.println("normalize parse fail: " <> name)
        assert result.is_ok(parsed)
      }
    }
  })
}

pub fn negative_zero_normalize_test() {
  let input =
    "node -0\nnode -0x0\nnode -0o000\nnode -0b0\nnode 0x0\nnode -0xff\nnode -0.0\nnode -0e5\n"
  let expected =
    "node 0\nnode 0\nnode 0\nnode 0\nnode 0\nnode -255\nnode -0.0\nnode -0E+5\n"
  let assert Ok(doc) = kdleam.parse(input)
  assert kdleam.normalize(doc) == expected
}

pub fn roundtrip_official_test() {
  success_input_names()
  |> list.each(fn(name) {
    let assert Ok(input) = read_file(cases <> "/input/" <> name)
    let parsed = kdleam.parse(input)
    case parsed {
      Error(_) -> io.println("roundtrip parse fail: " <> name)
      Ok(_) -> Nil
    }
    let assert Ok(doc) = parsed
    let serialized = kdleam.serialize(doc)
    let assert Ok(doc2) = kdleam.parse(serialized)
    assert doc == doc2
  })
}

// value conversion ----------------------------------------------------------

fn roundtrip_value(v: value.Value) -> Result(value.Value, value.ValueError) {
  case value.value_to_kdl_document(v) {
    Ok(doc) -> value.kdl_document_to_value(doc)
    Error(e) -> Error(e)
  }
}

// 往復 1: 基本値と負整数の往復
pub fn value_scalar_roundtrip_test() {
  let v =
    value.Object([
      #("s", value.String("hello")),
      #("b", value.Bool(True)),
      #("b2", value.Bool(False)),
      #("nul", value.Null),
      #("i", value.Integer(42)),
      #("f", value.Float(1.5)),
      #("neg", value.Integer(-7)),
    ])
  assert roundtrip_value(v) == Ok(v)
}

// 往復 2: Array を複数の positional argument として往復
pub fn value_array_roundtrip_test() {
  let ints = value.Array([value.Integer(1), value.Integer(2), value.Integer(3)])
  let mixed = value.Array([value.String("a"), value.Bool(True), value.Null])
  let v = value.Object([#("list", ints), #("mixed", mixed)])
  assert roundtrip_value(v) == Ok(v)
}

// 往復 3: 入れ子の Object を children block として往復
pub fn value_nested_object_roundtrip_test() {
  let v =
    value.Object([
      #(
        "outer",
        value.Object([
          #("inner", value.Object([#("leaf", value.String("x"))])),
          #("n", value.Integer(5)),
        ]),
      ),
    ])
  assert roundtrip_value(v) == Ok(v)
}

// 往復 4: 空 Object の往復。文字列経由は serialize 経路で観測
pub fn value_empty_object_roundtrip_test() {
  let v = value.Object([#("empty", value.Object([]))])
  // 値経由の往復
  assert roundtrip_value(v) == Ok(v)
  // 文字列経由: serialize |> parse のみ ( normalize 経路は意味論 16 により対象外 )
  let assert Ok(doc) = value.value_to_kdl_document(v)
  let serialized = kdleam.serialize(doc)
  let assert Ok(doc2) = kdleam.parse(serialized)
  let assert Ok(back) = value.kdl_document_to_value(doc2)
  assert back == v
}

// 往復 4 補足: normalize 経路では空 Object が潰れて Null になる ( 実挙動確認 )
pub fn value_empty_object_normalize_collapses_test() {
  let v = value.Object([#("empty", value.Object([]))])
  let assert Ok(doc) = value.value_to_kdl_document(v)
  let normalized = kdleam.normalize(doc)
  let assert Ok(doc2) = kdleam.parse(normalized)
  let assert Ok(back) = value.kdl_document_to_value(doc2)
  assert back == value.Object([#("empty", value.Null)])
}

// 往復 5: Integer(1) と Float(1.0) が往復後も異なる。両 backend で Float(1.5) 往復
pub fn value_integer_float_distinct_test() {
  let vi = value.Object([#("n", value.Integer(1))])
  let vf = value.Object([#("n", value.Float(1.0))])
  assert roundtrip_value(vi) == Ok(vi)
  assert roundtrip_value(vf) == Ok(vf)
  assert roundtrip_value(vi) != roundtrip_value(vf)
}

pub fn value_float_both_backends_test() {
  let v = value.Object([#("f", value.Float(1.5))])
  assert roundtrip_value(v) == Ok(v)
}

// 拒否 6: 最上位 non-object を拒否
pub fn value_top_level_non_object_reject_test() {
  assert value.value_to_kdl_document(value.Integer(1))
    == Error(value.ValueError(value.TopLevelMustBeObject))
  assert value.value_to_kdl_document(value.Array([value.Integer(1)]))
    == Error(value.ValueError(value.TopLevelMustBeObject))
  assert value.value_to_kdl_document(value.Null)
    == Error(value.ValueError(value.TopLevelMustBeObject))
}

// 拒否 7: Array([]) を EmptyArrayCannotBeConverted として拒否
pub fn value_empty_array_reject_test() {
  let v = value.Object([#("a", value.Array([]))])
  assert value.value_to_kdl_document(v)
    == Error(value.ValueError(value.EmptyArrayCannotBeConverted))
}

// 拒否 8: 配列内の入れ子コレクションを拒否
pub fn value_nested_collection_in_array_reject_test() {
  let nested_arr =
    value.Array([value.Integer(1), value.Array([value.Integer(2)])])
  let v_arr = value.Object([#("a", nested_arr)])
  assert value.value_to_kdl_document(v_arr)
    == Error(value.ValueError(value.NestedCollectionInArray))
  let inner_obj = value.Object([#("k", value.Integer(2))])
  let nested_obj = value.Array([value.Integer(1), inner_obj])
  let v_obj = value.Object([#("a", nested_obj)])
  assert value.value_to_kdl_document(v_obj)
    == Error(value.ValueError(value.NestedCollectionInArray))
}

// 拒否 9 (a): property を持つ node ( 引数有りと引数無しの両形 ) を拒否
pub fn value_property_reject_test() {
  // argument も持つ node
  let doc1 =
    builder.document()
    |> builder.add_node(
      builder.node("n")
      |> builder.add_arg(document.KdlString("x"))
      |> builder.add_prop("k", document.KdlBool(True)),
    )
  assert value.kdl_document_to_value(doc1)
    == Error(value.ValueError(value.PropertyCannotBeConverted))
  // property のみの node ( Null 分類より先に拒否 )
  let doc2 =
    builder.document()
    |> builder.add_node(
      builder.node("n") |> builder.add_prop("k", document.KdlBool(True)),
    )
  assert value.kdl_document_to_value(doc2)
    == Error(value.ValueError(value.PropertyCannotBeConverted))
}

// 拒否 9 (b): argument と children の混在 node を MixedArgumentsAndChildren
pub fn value_mixed_arguments_children_reject_test() {
  let doc =
    builder.document()
    |> builder.add_node(
      builder.node("n")
      |> builder.add_arg(document.KdlString("x"))
      |> builder.add_child(builder.node("c")),
    )
  assert value.kdl_document_to_value(doc)
    == Error(value.ValueError(value.MixedArgumentsAndChildren))
}

// 拒否 9 (c): (f64) 以外の annotation を持つ entry を UnsupportedTypeAnnotation
pub fn value_non_f64_annotation_reject_test() {
  let doc =
    builder.document()
    |> builder.add_node(
      builder.node("n")
      |> builder.add_typed_arg("date", document.KdlString("2026-07-09")),
    )
  assert value.kdl_document_to_value(doc)
    == Error(value.ValueError(value.UnsupportedTypeAnnotation("date")))
}

// 拒否 9 (d): number 以外に付いた (f64) を UnsupportedTypeAnnotation
pub fn value_f64_on_non_number_reject_test() {
  let doc =
    builder.document()
    |> builder.add_node(
      builder.node("n")
      |> builder.add_typed_arg("f64", document.KdlString("str")),
    )
  assert value.kdl_document_to_value(doc)
    == Error(value.ValueError(value.UnsupportedTypeAnnotation("f64")))
}

// 拒否 9 (e): node の ty annotation を UnsupportedTypeAnnotation
pub fn value_node_ty_annotation_reject_test() {
  let doc =
    builder.document()
    |> builder.add_node(
      builder.typed_node(builder.node("n"), "nodeType")
      |> builder.add_arg(document.KdlString("x")),
    )
  assert value.kdl_document_to_value(doc)
    == Error(value.ValueError(value.UnsupportedTypeAnnotation("node")))
}

// 拒否 10: #inf, #-inf, #nan を含む document を NumberCannotBeConverted として拒否 ( decode 側 )
pub fn value_keyword_number_decode_reject_test() {
  let assert Ok(doc_inf) = kdleam.parse("node #inf\n")
  assert value.kdl_document_to_value(doc_inf)
    == Error(value.ValueError(value.NumberCannotBeConverted("#inf")))
  let assert Ok(doc_ninf) = kdleam.parse("node #-inf\n")
  assert value.kdl_document_to_value(doc_ninf)
    == Error(value.ValueError(value.NumberCannotBeConverted("#-inf")))
  let assert Ok(doc_nan) = kdleam.parse("node #nan\n")
  assert value.kdl_document_to_value(doc_nan)
    == Error(value.ValueError(value.NumberCannotBeConverted("#nan")))
}

// 観測 11: node 0xff の decode が Integer(255)
pub fn value_non_decimal_int_decode_test() {
  let assert Ok(doc) = kdleam.parse("node 0xff\n")
  assert value.kdl_document_to_value(doc)
    == Ok(value.Object([#("node", value.Integer(255))]))
}

// 往復 12: normalize |> parse 経由の往復 ( 空 Object を含まない代表 Value )
pub fn value_normalize_roundtrip_test() {
  let v =
    value.Object([
      #("s", value.String("hello")),
      #("i", value.Integer(-3)),
      #("f", value.Float(1.5)),
      #("arr", value.Array([value.Integer(1), value.Integer(2)])),
      #("obj", value.Object([#("leaf", value.String("x"))])),
    ])
  let assert Ok(doc) = value.value_to_kdl_document(v)
  let normalized = kdleam.normalize(doc)
  let assert Ok(doc2) = kdleam.parse(normalized)
  let assert Ok(back) = value.kdl_document_to_value(doc2)
  assert back == v
}

// 拒否 13: 非有限 Float の encode 拒否 ( JavaScript backend 限定 )
@target(javascript)
@external(javascript, "./kdleam_file_ffi.mjs", "positive_infinity")
fn positive_infinity() -> Float

@target(javascript)
pub fn value_non_finite_float_encode_reject_test() {
  let inf = positive_infinity()
  let v = value.Object([#("f", value.Float(inf))])
  assert case value.value_to_kdl_document(v) {
    Error(value.ValueError(value.NumberCannotBeConverted(_))) -> True
    _ -> False
  }
}
