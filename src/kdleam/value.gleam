//// KDL 文書と汎用的な値の表現を相互に変換する。

import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import kdleam/document.{
  type KdlDocument, type KdlEntry, type KdlNode, type KdlValue,
}

/// null、真偽値、整数、小数、文字列、配列、順序を持つ名前と値の列を表す。
pub type Value {
  Null
  Bool(Bool)
  Integer(Int)
  Float(Float)
  String(String)
  Array(List(Value))
  Object(List(#(String, Value)))
}

/// 変換に失敗した理由を保持する。
pub type ValueError {
  ValueError(reason: ValueErrorReason)
}

/// Value と KDL 文書の間で損失なく変換できない 7 種類の理由を表す。
pub type ValueErrorReason {
  TopLevelMustBeObject
  NestedCollectionInArray
  EmptyArrayCannotBeConverted
  PropertyCannotBeConverted
  MixedArgumentsAndChildren
  UnsupportedTypeAnnotation(String)
  NumberCannotBeConverted(String)
}

// Value -> KDL ---------------------------------------------------------------

/// 最上位の `Object` を文書へ損失なく変換し、表現できない値を `Error` にする。
pub fn value_to_kdl_document(value: Value) -> Result(KdlDocument, ValueError) {
  case value {
    Object(items) -> {
      case items_to_nodes(items, []) {
        Ok(nodes) -> Ok(document.new_document(nodes))
        Error(e) -> Error(e)
      }
    }
    _ -> Error(ValueError(TopLevelMustBeObject))
  }
}

fn items_to_nodes(
  items: List(#(String, Value)),
  acc: List(KdlNode),
) -> Result(List(KdlNode), ValueError) {
  case items {
    [] -> Ok(list.reverse(acc))
    [#(key, value), ..rest] ->
      case value_to_node(key, value) {
        Ok(node) -> items_to_nodes(rest, [node, ..acc])
        Error(e) -> Error(e)
      }
  }
}

fn value_to_node(name: String, value: Value) -> Result(KdlNode, ValueError) {
  case value {
    Null ->
      Ok(document.new_node(name: name, entries: [], children: None, ty: None))
    Bool(_) | Integer(_) | Float(_) | String(_) ->
      case value_to_entry(value) {
        Ok(entry) ->
          Ok(document.new_node(
            name: name,
            entries: [entry],
            children: None,
            ty: None,
          ))
        Error(e) -> Error(e)
      }
    Array([]) -> Error(ValueError(EmptyArrayCannotBeConverted))
    Array(elements) ->
      case array_to_entries(elements, []) {
        Ok(entries) ->
          Ok(document.new_node(
            name: name,
            entries: entries,
            children: None,
            ty: None,
          ))
        Error(e) -> Error(e)
      }
    Object(items) ->
      case items_to_nodes(items, []) {
        Ok(nodes) ->
          Ok(document.new_node(
            name: name,
            entries: [],
            children: Some(nodes),
            ty: None,
          ))
        Error(e) -> Error(e)
      }
  }
}

fn array_to_entries(
  elements: List(Value),
  acc: List(KdlEntry),
) -> Result(List(KdlEntry), ValueError) {
  case elements {
    [] -> Ok(list.reverse(acc))
    [element, ..rest] ->
      case element {
        Array(_) | Object(_) -> Error(ValueError(NestedCollectionInArray))
        _ ->
          case value_to_entry(element) {
            Ok(entry) -> array_to_entries(rest, [entry, ..acc])
            Error(e) -> Error(e)
          }
      }
  }
}

fn value_to_entry(value: Value) -> Result(KdlEntry, ValueError) {
  case value {
    Null -> Ok(document.KdlArgument(ty: None, value: document.KdlNull))
    Bool(b) -> Ok(document.KdlArgument(ty: None, value: document.KdlBool(b)))
    String(s) ->
      Ok(document.KdlArgument(ty: None, value: document.KdlString(s)))
    Integer(i) -> {
      let assert Ok(number) =
        document.new_number(int.to_string(i), Some(i), Some(int.to_float(i)))
      Ok(document.KdlArgument(ty: None, value: document.KdlNumberValue(number)))
    }
    Float(f) ->
      case is_finite_float(f) {
        False -> Error(ValueError(NumberCannotBeConverted(float.to_string(f))))
        True -> {
          let assert Ok(number) =
            document.new_number(float.to_string(f), None, Some(f))
          Ok(document.KdlArgument(
            ty: Some("f64"),
            value: document.KdlNumberValue(number),
          ))
        }
      }
    // Array and Object cannot appear as a nested entry value.
    Array(_) | Object(_) -> Error(ValueError(NestedCollectionInArray))
  }
}

// MACABRE DELTA: upstream defines this twice via @target(erlang) and
// @target(javascript); macabre has no per-target dispatch for python, so use
// the portable form (x -. x == 0 is False exactly when x is infinite/NaN).
fn is_finite_float(f: Float) -> Bool {
  f -. f == 0.0
}

// KDL -> Value ---------------------------------------------------------------

/// 文書を `Object` へ損失なく変換する。
///
/// プロパティ、未対応の型注釈、混在した構造、表現できない数値は `Error` にする。
pub fn kdl_document_to_value(doc: KdlDocument) -> Result(Value, ValueError) {
  case nodes_to_items(document.nodes(doc), []) {
    Ok(items) -> Ok(Object(items))
    Error(e) -> Error(e)
  }
}

fn nodes_to_items(
  nodes: List(KdlNode),
  acc: List(#(String, Value)),
) -> Result(List(#(String, Value)), ValueError) {
  case nodes {
    [] -> Ok(list.reverse(acc))
    [node, ..rest] ->
      case node_to_value(node) {
        Ok(value) ->
          nodes_to_items(rest, [#(document.name(node), value), ..acc])
        Error(e) -> Error(e)
      }
  }
}

fn node_to_value(node: KdlNode) -> Result(Value, ValueError) {
  // Stage 1: pre-rejection (takes priority over stage 2 classification).
  case stage_one_reject(node) {
    Some(e) -> Error(e)
    None -> stage_two_classify(node)
  }
}

fn stage_one_reject(node: KdlNode) -> Option(ValueError) {
  let entries = document.entries(node)
  // node ty annotation is unsupported (no place in Value).
  case document.ty(node) {
    Some(_) -> Some(ValueError(UnsupportedTypeAnnotation("node")))
    None ->
      case has_property(entries) {
        True -> Some(ValueError(PropertyCannotBeConverted))
        False -> check_entry_annotations(entries)
      }
  }
}

fn has_property(entries: List(KdlEntry)) -> Bool {
  list.any(entries, fn(entry) {
    case entry {
      document.KdlProperty(..) -> True
      _ -> False
    }
  })
}

fn check_entry_annotations(entries: List(KdlEntry)) -> Option(ValueError) {
  case entries {
    [] -> None
    [entry, ..rest] ->
      case document.entry_ty(entry) {
        None -> check_entry_annotations(rest)
        Some("f64") ->
          // (f64) is only allowed on a number value.
          case document.value(entry) {
            document.KdlNumberValue(_) -> check_entry_annotations(rest)
            _ -> Some(ValueError(UnsupportedTypeAnnotation("f64")))
          }
        Some(other) -> Some(ValueError(UnsupportedTypeAnnotation(other)))
      }
  }
}

fn stage_two_classify(node: KdlNode) -> Result(Value, ValueError) {
  let args = arguments(node)
  case document.children(node), args {
    None, [] -> Ok(Null)
    None, [entry] -> value_of_entry(entry)
    None, entries -> array_of_entries(entries, [])
    Some(_), [_, ..] -> Error(ValueError(MixedArgumentsAndChildren))
    Some(nodes), [] ->
      case nodes_to_items(nodes, []) {
        Ok(items) -> Ok(Object(items))
        Error(e) -> Error(e)
      }
  }
}

fn arguments(node: KdlNode) -> List(KdlEntry) {
  document.entries(node)
  |> list.filter(fn(entry) {
    case entry {
      document.KdlArgument(..) -> True
      _ -> False
    }
  })
}

fn array_of_entries(
  entries: List(KdlEntry),
  acc: List(Value),
) -> Result(Value, ValueError) {
  case entries {
    [] -> Ok(Array(list.reverse(acc)))
    [entry, ..rest] ->
      case value_of_entry(entry) {
        Ok(value) -> array_of_entries(rest, [value, ..acc])
        Error(e) -> Error(e)
      }
  }
}

fn value_of_entry(entry: KdlEntry) -> Result(Value, ValueError) {
  let value = document.value(entry)
  case value {
    document.KdlNull -> Ok(Null)
    document.KdlBool(b) -> Ok(Bool(b))
    document.KdlString(s) -> Ok(String(s))
    document.KdlNumberValue(_) ->
      case document.entry_ty(entry) {
        Some("f64") -> number_to_float(value)
        _ -> number_to_value(value)
      }
  }
}

fn number_to_value(value: KdlValue) -> Result(Value, ValueError) {
  case document.as_int(value) {
    Some(i) -> Ok(Integer(i))
    None ->
      case document.as_float(value) {
        Some(f) -> Ok(Float(f))
        None -> Error(ValueError(NumberCannotBeConverted(raw_of(value))))
      }
  }
}

fn number_to_float(value: KdlValue) -> Result(Value, ValueError) {
  case document.as_float(value) {
    Some(f) -> Ok(Float(f))
    None ->
      case document.as_int(value) {
        Some(i) -> Ok(Float(int.to_float(i)))
        None -> Error(ValueError(NumberCannotBeConverted(raw_of(value))))
      }
  }
}

fn raw_of(value: KdlValue) -> String {
  case document.raw_number(value) {
    Some(raw) -> raw
    None -> ""
  }
}
