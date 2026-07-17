import { readdirSync, readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { Ok, Error as GleamError } from "./gleam.mjs";

export function list_dir(path) {
  try {
    return new Ok(List_from_array(readdirSync(path)));
  } catch (err) {
    return new GleamError(err.code ?? "unknown");
  }
}

export function read_file(path) {
  try {
    const content = readFileSync(path, "utf8");
    return new Ok(content);
  } catch (err) {
    return new GleamError(err.code ?? "unknown");
  }
}

export function sha256_hex(input) {
  return createHash("sha256").update(input, "utf8").digest("hex");
}

export function json_stringify(value) {
  return JSON.stringify(value);
}

export function json_parse(text) {
  try {
    return new Ok(JSON.parse(text));
  } catch (err) {
    return new GleamError(err.message ?? "parse error");
  }
}

export function read_first_node_name(obj) {
  return obj.nodes[0].name;
}

export function read_prop_value_string(obj, key) {
  const node = obj.nodes[0];
  const entry = node.entries.find(
    (e) => e.kind === "property" && e.key === key,
  );
  if (entry === undefined) {
    return "";
  }
  return String(entry.value.value);
}

export function positive_infinity() {
  return Infinity;
}

import { toList } from "./gleam.mjs";

function List_from_array(arr) {
  return toList(arr);
}
