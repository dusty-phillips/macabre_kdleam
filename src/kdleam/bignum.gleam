import gleam/int
import gleam/list
import gleam/string

@internal
pub fn base_to_decimal(digits: String, base: Int) -> Result(String, Nil) {
  case string.to_graphemes(digits) {
    [] -> Error(Nil)
    graphemes ->
      case decode_digits(graphemes, base, []) {
        Error(_) -> Error(Nil)
        Ok(values) -> Ok(digits_to_string(convert(values, base)))
      }
  }
}

fn decode_digits(
  graphemes: List(String),
  base: Int,
  acc: List(Int),
) -> Result(List(Int), Nil) {
  case graphemes {
    [] -> Ok(list.reverse(acc))
    [g, ..rest] ->
      case digit_value(g) {
        Error(_) -> Error(Nil)
        Ok(v) ->
          case v < base {
            False -> Error(Nil)
            True -> decode_digits(rest, base, [v, ..acc])
          }
      }
  }
}

fn digit_value(g: String) -> Result(Int, Nil) {
  case g {
    "0" -> Ok(0)
    "1" -> Ok(1)
    "2" -> Ok(2)
    "3" -> Ok(3)
    "4" -> Ok(4)
    "5" -> Ok(5)
    "6" -> Ok(6)
    "7" -> Ok(7)
    "8" -> Ok(8)
    "9" -> Ok(9)
    "a" | "A" -> Ok(10)
    "b" | "B" -> Ok(11)
    "c" | "C" -> Ok(12)
    "d" | "D" -> Ok(13)
    "e" | "E" -> Ok(14)
    "f" | "F" -> Ok(15)
    _ -> Error(Nil)
  }
}

fn convert(source_digits: List(Int), source_base: Int) -> List(Int) {
  convert_loop(source_digits, source_base, [0])
}

fn convert_loop(
  source_digits: List(Int),
  source_base: Int,
  acc: List(Int),
) -> List(Int) {
  case source_digits {
    [] -> strip_leading_zeros(list.reverse(acc))
    [d, ..rest] -> convert_loop(rest, source_base, mul_add(acc, source_base, d))
  }
}

fn mul_add(digits: List(Int), factor: Int, addend: Int) -> List(Int) {
  mul_add_loop(digits, factor, addend, [])
}

fn mul_add_loop(
  digits: List(Int),
  factor: Int,
  carry: Int,
  acc: List(Int),
) -> List(Int) {
  case digits {
    [] ->
      case carry {
        0 -> list.reverse(acc)
        _ -> mul_add_loop([], factor, carry / 10, [carry % 10, ..acc])
      }
    [d, ..rest] -> {
      let value = d * factor + carry
      let digit = value % 10
      let next_carry = value / 10
      mul_add_loop(rest, factor, next_carry, [digit, ..acc])
    }
  }
}

fn strip_leading_zeros(digits: List(Int)) -> List(Int) {
  case digits {
    [0, next, ..rest] -> strip_leading_zeros([next, ..rest])
    _ -> digits
  }
}

fn digits_to_string(digits: List(Int)) -> String {
  case digits {
    [] -> "0"
    _ ->
      digits
      |> list.map(int.to_string)
      |> string.join("")
  }
}
