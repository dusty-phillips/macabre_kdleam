import kdleam
import kdleam/builder
import kdleam/document
import kdleam/error
import kdleam/json
import kdleam/value

pub fn public_imports_test() {
  let node =
    builder.node("item")
    |> builder.add_arg(document.KdlString("hello"))
    |> builder.add_prop("ok", document.KdlBool(True))
  let doc = builder.document() |> builder.add_node(node)
  assert kdleam.serialize(doc) == "item \"hello\" ok=#true\n"
  let assert Error(err) = kdleam.parse("1bad\n")
  let error.KdlError(kind: kind, ..) = err
  let error.KdlErrorKind(tag: _) = kind
  case kind {
    error.KdlErrorKind(tag: _) -> Nil
  }
}

pub fn public_value_api_test() {
  let input = value.Object([#("greeting", value.String("hi"))])
  let assert Ok(doc) = value.value_to_kdl_document(input)
  let assert Ok(output) = value.kdl_document_to_value(doc)
  assert output == input
}

pub fn public_json_api_test() {
  let assert Ok(doc) = kdleam.parse("node 1\n")
  assert json.document_to_json(doc)
    == "{\"nodes\":[{\"name\":\"node\",\"ty\":null,\"entries\":[{\"kind\":\"argument\",\"ty\":null,\"value\":{\"kind\":\"number\",\"raw\":\"1\",\"decimal\":\"1\"}}],\"children\":null}]}"
  let assert Error(err) = kdleam.parse("(type)")
  assert json.error_to_json(err)
    == "{\"line\":1,\"col\":7,\"tag\":\"UnexpectedEof\",\"char\":null}"
}
