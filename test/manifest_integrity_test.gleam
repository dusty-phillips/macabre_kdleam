import gleam/list
import gleam/string

type FileError

@external(erlang, "kdleam_file_ffi", "list_dir")
@external(python, "kdleam_file_ffi", "list_dir")
@external(javascript, "./kdleam_file_ffi.mjs", "list_dir")
fn list_dir(path: String) -> Result(List(String), FileError)

@external(erlang, "kdleam_file_ffi", "read_file")
@external(python, "kdleam_file_ffi", "read_file")
@external(javascript, "./kdleam_file_ffi.mjs", "read_file")
fn read_file(path: String) -> Result(String, FileError)

@external(erlang, "kdleam_file_ffi", "sha256_hex")
@external(python, "kdleam_file_ffi", "sha256_hex")
@external(javascript, "./kdleam_file_ffi.mjs", "sha256_hex")
fn sha256_hex(input: String) -> String

const cases_dir = "test/kdl-test-cases"

const manifest_path = "test/kdl-test-cases/manifest.sha256"

fn kdl_paths(subdir: String) -> List(String) {
  let assert Ok(names) = list_dir(cases_dir <> "/" <> subdir)
  names
  |> list.filter(string.ends_with(_, ".kdl"))
  |> list.map(fn(name) { subdir <> "/" <> name })
}

pub fn manifest_covers_all_expected_and_input_files_test() {
  let assert Ok(manifest) = read_file(manifest_path)
  let lines =
    manifest
    |> string.split("\n")
    |> list.filter(fn(l) { l != "" })

  let entries =
    list.map(lines, fn(line) {
      let assert Ok(pair) = string.split_once(line, "  ")
      pair
    })

  let manifest_paths = list.map(entries, fn(entry) { entry.1 })

  let input_paths = kdl_paths("input")
  let expected_paths = kdl_paths("expected_kdl")
  let file_paths = list.append(input_paths, expected_paths)

  // 行数は入力側と期待側の件数合計に一致する派生等式で照合する
  assert list.length(lines)
    == list.length(input_paths) + list.length(expected_paths)

  // 実在する検査 file が目録に登録されているかを検査する
  list.each(file_paths, fn(path) {
    assert list.contains(manifest_paths, path)
  })

  // 目録の各行に対応する検査 file が実在するかを検査する
  list.each(manifest_paths, fn(path) {
    assert list.contains(file_paths, path)
  })

  // 既存のハッシュ照合をそのまま維持する
  list.each(entries, fn(entry) {
    let #(expected_hash, relative_path) = entry
    let full_path = cases_dir <> "/" <> relative_path
    let assert Ok(content) = read_file(full_path)
    let actual_hash = sha256_hex(content)
    assert actual_hash == expected_hash
  })
}
