//// KDL 文書の型、構築関数、問い合わせ関数を提供する。

import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}

/// 順序を持つノード列である。
pub type KdlDocument {
  KdlDocument(nodes: List(KdlNode))
}

/// 型注釈、名前、順序を持つ項目列、任意の子ノード列である。
pub type KdlNode {
  KdlNode(
    ty: Option(String),
    name: String,
    entries: List(KdlEntry),
    children: Option(List(KdlNode)),
  )
}

/// 引数または名前付きプロパティである。
pub type KdlEntry {
  KdlArgument(ty: Option(String), value: KdlValue)
  KdlProperty(key: String, ty: Option(String), value: KdlValue)
}

/// 文字列、数値、真偽値、null のいずれかである。
pub type KdlValue {
  KdlString(String)
  KdlNumberValue(KdlNumber)
  KdlBool(Bool)
  KdlNull
}

/// 入力の生表現と、表現可能な整数・小数の値を保持する。
pub opaque type KdlNumber {
  KdlNumber(raw: String, as_int: Option(Int), as_float: Option(Float))
}

@internal
pub fn new_number_unchecked(
  raw: String,
  as_int: Option(Int),
  as_float: Option(Float),
) -> KdlNumber {
  KdlNumber(raw: raw, as_int: as_int, as_float: as_float)
}

/// 検証済みの KDL v2 数値表現と整合する数値の値から数値を作る。
///
/// 数値表現は呼び出し側で妥当性を確認する。空文字列は失敗する。
/// 整数値を指定する場合は、その整数を小数へ変換した値も指定する。
/// 数値構文そのものの検証には `kdleam.parse` を使う。
pub fn new_number(
  raw: String,
  as_int: Option(Int),
  as_float: Option(Float),
) -> Result(KdlNumber, Nil) {
  case raw {
    "" -> Error(Nil)
    _ ->
      case as_int {
        Some(i) ->
          case as_float == Some(int.to_float(i)) {
            True -> Ok(KdlNumber(raw: raw, as_int: as_int, as_float: as_float))
            False -> Error(Nil)
          }
        None -> Ok(KdlNumber(raw: raw, as_int: as_int, as_float: as_float))
      }
  }
}

@internal
pub fn number_raw(n: KdlNumber) -> String {
  n.raw
}

/// 指定したノード列から文書を作る。
pub fn new_document(nodes nodes: List(KdlNode)) -> KdlDocument {
  KdlDocument(nodes: nodes)
}

/// 指定した名前、項目、子ノード、型注釈からノードを作る。
pub fn new_node(
  name name: String,
  entries entries: List(KdlEntry),
  children children: Option(List(KdlNode)),
  ty ty: Option(String),
) -> KdlNode {
  KdlNode(ty: ty, name: name, entries: entries, children: children)
}

/// 文書のノード列を返す。
pub fn nodes(doc: KdlDocument) -> List(KdlNode) {
  let KdlDocument(nodes: nodes) = doc
  nodes
}

/// 先頭ノードを返し、空の文書では `None` を返す。
pub fn first_node(doc: KdlDocument) -> Option(KdlNode) {
  case nodes(doc) {
    [node, ..] -> Some(node)
    [] -> None
  }
}

/// ノード名を返す。
pub fn name(node: KdlNode) -> String {
  let KdlNode(name: name, ..) = node
  name
}

/// ノードの型注釈を返し、無い場合は `None` を返す。
pub fn ty(node: KdlNode) -> Option(String) {
  let KdlNode(ty: ty, ..) = node
  ty
}

/// ノードの項目列を返す。
pub fn entries(node: KdlNode) -> List(KdlEntry) {
  let KdlNode(entries: entries, ..) = node
  entries
}

/// 子ノード列を返し、子ブロックが無い場合は `None` を返す。
pub fn children(node: KdlNode) -> Option(List(KdlNode)) {
  let KdlNode(children: children, ..) = node
  children
}

/// 引数またはプロパティの値を返す。
pub fn value(entry: KdlEntry) -> KdlValue {
  case entry {
    KdlArgument(value: value, ..) -> value
    KdlProperty(value: value, ..) -> value
  }
}

/// 項目の型注釈を返し、無い場合は `None` を返す。
pub fn entry_ty(entry: KdlEntry) -> Option(String) {
  case entry {
    KdlArgument(ty: ty, ..) -> ty
    KdlProperty(ty: ty, ..) -> ty
  }
}

/// 指定した名前に最初に一致するプロパティの値を返し、無い場合は `None` を返す。
pub fn get(node: KdlNode, key: String) -> Option(KdlValue) {
  entries(node)
  |> list.find_map(fn(entry) {
    case entry {
      KdlProperty(key: k, value: value, ..) ->
        case k == key {
          True -> Ok(value)
          False -> Error(Nil)
        }
      _ -> Error(Nil)
    }
  })
  |> result_to_option
}

/// 最初の引数の値を返し、無い場合は `None` を返す。
pub fn first_arg(node: KdlNode) -> Option(KdlValue) {
  entries(node)
  |> list.find_map(fn(entry) {
    case entry {
      KdlArgument(value: value, ..) -> Ok(value)
      _ -> Error(Nil)
    }
  })
  |> result_to_option
}

/// 文字列値を返し、値の種類が異なる場合は `None` を返す。
pub fn as_string(value: KdlValue) -> Option(String) {
  case value {
    KdlString(value) -> Some(value)
    _ -> None
  }
}

/// 真偽値を返し、値の種類が異なる場合は `None` を返す。
pub fn as_bool(value: KdlValue) -> Option(Bool) {
  case value {
    KdlBool(value) -> Some(value)
    _ -> None
  }
}

/// 表現可能な整数を返し、値の種類または表現範囲が合わない場合は `None` を返す。
pub fn as_int(value: KdlValue) -> Option(Int) {
  case value {
    KdlNumberValue(KdlNumber(as_int: value, ..)) -> value
    _ -> None
  }
}

/// 表現可能な小数を返し、値の種類または表現範囲が合わない場合は `None` を返す。
pub fn as_float(value: KdlValue) -> Option(Float) {
  case value {
    KdlNumberValue(KdlNumber(as_float: value, ..)) -> value
    _ -> None
  }
}

/// 数値の生表現を返し、値の種類が異なる場合は `None` を返す。
pub fn raw_number(value: KdlValue) -> Option(String) {
  case value {
    KdlNumberValue(KdlNumber(raw: raw, ..)) -> Some(raw)
    _ -> None
  }
}

/// 最初の引数が文字列なら返し、それ以外は `None` を返す。
pub fn first_string_arg(node: KdlNode) -> Option(String) {
  case first_arg(node) {
    Some(value) -> as_string(value)
    None -> None
  }
}

/// 指定した名前に最初に一致する子ノードを返し、無い場合は `None` を返す。
pub fn find_child(node: KdlNode, child_name: String) -> Option(KdlNode) {
  case children(node) {
    Some(children) ->
      list.find(children, fn(child) { name(child) == child_name })
    None -> Error(Nil)
  }
  |> result_to_option
}

/// 指定した名前に一致するすべての子ノードを順序どおり返す。
pub fn find_children(node: KdlNode, child_name: String) -> List(KdlNode) {
  case children(node) {
    Some(children) ->
      list.filter(children, fn(child) { name(child) == child_name })
    None -> []
  }
}

/// 指定したプロパティが文字列なら返し、それ以外は `None` を返す。
pub fn string_prop(node: KdlNode, key: String) -> Option(String) {
  case get(node, key) {
    Some(value) -> as_string(value)
    None -> None
  }
}

/// 指定したプロパティが真偽値なら返し、それ以外は `None` を返す。
pub fn bool_prop(node: KdlNode, key: String) -> Option(Bool) {
  case get(node, key) {
    Some(value) -> as_bool(value)
    None -> None
  }
}

/// 指定したプロパティが表現可能な整数なら返し、それ以外は `None` を返す。
pub fn int_prop(node: KdlNode, key: String) -> Option(Int) {
  case get(node, key) {
    Some(value) -> as_int(value)
    None -> None
  }
}

/// 指定した名前の子ノードから、最初の引数が文字列である値だけを順序どおり返す。
pub fn string_child_values(node: KdlNode, child_name: String) -> List(String) {
  find_children(node, child_name)
  |> list.filter_map(fn(child) {
    case first_string_arg(child) {
      Some(value) -> Ok(value)
      None -> Error(Nil)
    }
  })
}

fn result_to_option(result: Result(a, b)) -> Option(a) {
  case result {
    Ok(value) -> Some(value)
    Error(_) -> None
  }
}
