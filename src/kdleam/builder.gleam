//// KDL 文書とノードを構築する。

import gleam/list
import gleam/option.{None, Some}
import kdleam/document.{
  type KdlDocument, type KdlEntry, type KdlNode, type KdlValue,
}

/// 空の文書を作る。
pub fn document() -> KdlDocument {
  document.KdlDocument(nodes: [])
}

/// 型注釈、項目、子ブロックを持たないノードを作る。
pub fn node(name: String) -> KdlNode {
  document.KdlNode(ty: None, name: name, entries: [], children: None)
}

/// ノードへ型注釈を設定する。
pub fn typed_node(node: KdlNode, ty: String) -> KdlNode {
  let document.KdlNode(name: name, entries: entries, children: children, ..) =
    node
  document.KdlNode(
    ty: Some(ty),
    name: name,
    entries: entries,
    children: children,
  )
}

/// 型注釈を持たない引数を末尾へ加える。
pub fn add_arg(node: KdlNode, value: KdlValue) -> KdlNode {
  add_entry(node, document.KdlArgument(ty: None, value: value))
}

/// 型注釈を持つ引数を末尾へ加える。
pub fn add_typed_arg(node: KdlNode, ty: String, value: KdlValue) -> KdlNode {
  add_entry(node, document.KdlArgument(ty: Some(ty), value: value))
}

/// 型注釈を持たないプロパティを末尾へ加える。
pub fn add_prop(node: KdlNode, key: String, value: KdlValue) -> KdlNode {
  add_entry(node, document.KdlProperty(key: key, ty: None, value: value))
}

/// 型注釈を持つプロパティを末尾へ加える。
pub fn add_typed_prop(
  node: KdlNode,
  key: String,
  ty: String,
  value: KdlValue,
) -> KdlNode {
  add_entry(node, document.KdlProperty(key: key, ty: Some(ty), value: value))
}

/// 子ノードを末尾へ加える。
pub fn add_child(node: KdlNode, child: KdlNode) -> KdlNode {
  let document.KdlNode(ty: ty, name: name, entries: entries, children: children) =
    node
  let kids = case children {
    Some(kids) -> list.append(kids, [child])
    None -> [child]
  }
  document.KdlNode(ty: ty, name: name, entries: entries, children: Some(kids))
}

/// 文書の末尾へノードを加える。
pub fn add_node(doc: KdlDocument, node: KdlNode) -> KdlDocument {
  let document.KdlDocument(nodes: nodes) = doc
  document.KdlDocument(nodes: list.append(nodes, [node]))
}

fn add_entry(node: KdlNode, entry: KdlEntry) -> KdlNode {
  let document.KdlNode(ty: ty, name: name, entries: entries, children: children) =
    node
  document.KdlNode(
    ty: ty,
    name: name,
    entries: list.append(entries, [entry]),
    children: children,
  )
}
