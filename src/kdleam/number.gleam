import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import kdleam/bignum
import kdleam/document.{type KdlNumber}
import kdleam/error.{type KdlError}
import kdleam/scanner.{type Scanner}

@internal
pub fn parse_keyword_number(
  s: Scanner,
) -> Result(#(Option(KdlNumber), Scanner), KdlError) {
  case scanner.peek(s) {
    Some("#") -> {
      let candidates = [
        #("#-inf", "#-inf"),
        #("#inf", "#inf"),
        #("#nan", "#nan"),
      ]
      case scanner.try_tokens(s, candidates) {
        #(Some(keyword), next) ->
          Ok(#(Some(document.new_number_unchecked(keyword, None, None)), next))
        #(None, next) -> Ok(#(None, next))
      }
    }
    _ -> Ok(#(None, s))
  }
}

@internal
pub fn parse_number(
  s: Scanner,
) -> Result(#(Option(KdlNumber), Scanner), KdlError) {
  let start = s
  let #(sign, s1) = case scanner.peek(s) {
    Some("+") -> {
      let #(_, n) = scanner.advance(s)
      #(Some("+"), n)
    }
    Some("-") -> {
      let #(_, n) = scanner.advance(s)
      #(Some("-"), n)
    }
    _ -> #(None, s)
  }
  case scanner.peek(s1) {
    Some("0") ->
      case scanner.peek_next(s1) {
        Some(marker) ->
          case scanner.radix_of_marker(marker) {
            Some(base) -> parse_prefixed(start, s1, sign, base)
            None -> parse_decimal(start, s1)
          }
        None -> parse_decimal(start, s1)
      }
    Some(ch) ->
      case scanner.is_ascii_digit(ch) {
        True -> parse_decimal(start, s1)
        False -> Ok(#(None, start))
      }
    _ -> Ok(#(None, start))
  }
}

fn parse_prefixed(
  start: Scanner,
  s: Scanner,
  sign: Option(String),
  base: Int,
) -> Result(#(Option(KdlNumber), Scanner), KdlError) {
  let #(_, s1) = scanner.advance(s)
  let #(_, s2) = scanner.advance(s1)
  case scanner.peek(s2) {
    Some(ch) ->
      case digit_valid(ch, base) {
        True -> {
          let #(_, s3) = collect_base_digits(s2, base, [])
          use s4 <- result.try(reject_identifier_after_number(s3))
          let raw = raw_between(start, s3)
          let digits = raw_between(s2, s3)
          let as_int = decimal_int_of_prefixed(digits, sign, base)
          let as_float = case as_int {
            Some(v) -> Some(int.to_float(v))
            None -> None
          }
          Ok(#(Some(document.new_number_unchecked(raw, as_int, as_float)), s4))
        }
        False -> Error(scanner.make_error(s2, error.InvalidNumber))
      }
    _ -> Error(scanner.make_error(s2, error.InvalidNumber))
  }
}

fn decimal_int_of_prefixed(
  digits: String,
  sign: Option(String),
  base: Int,
) -> Option(Int) {
  case bignum.base_to_decimal(scanner.clean_underscores(digits), base) {
    Error(_) -> None
    Ok(decimal) -> {
      let signed = case sign, decimal {
        Some("-"), "0" -> decimal
        Some("-"), _ -> "-" <> decimal
        _, _ -> decimal
      }
      case int.parse(signed) {
        Ok(v) ->
          case int.to_string(v) == signed {
            True -> Some(v)
            False -> None
          }
        Error(_) -> None
      }
    }
  }
}

fn collect_base_digits(
  s: Scanner,
  base: Int,
  acc: List(String),
) -> #(List(String), Scanner) {
  case scanner.peek(s) {
    Some("_") -> {
      let #(_, n) = scanner.advance(s)
      collect_base_digits(n, base, ["_", ..acc])
    }
    Some(ch) ->
      case digit_valid(ch, base) {
        True -> {
          let #(_, n) = scanner.advance(s)
          collect_base_digits(n, base, [ch, ..acc])
        }
        False -> #(list.reverse(acc), s)
      }
    _ -> #(list.reverse(acc), s)
  }
}

fn digit_valid(ch: String, base: Int) -> Bool {
  let c = scanner.codepoint(ch)
  case base {
    2 -> ch == "0" || ch == "1"
    8 -> c >= 48 && c <= 55
    10 -> scanner.is_ascii_digit(ch)
    16 -> scanner.is_hex_digit(ch)
    _ -> False
  }
}

fn parse_decimal(
  start: Scanner,
  s: Scanner,
) -> Result(#(Option(KdlNumber), Scanner), KdlError) {
  let #(int_digits, s1) = collect_dec_part(s, [])
  case int_digits {
    [] -> Ok(#(None, start))
    _ -> {
      let #(has_dot, _frac_digits, s2) = case scanner.peek(s1) {
        Some(".") ->
          case option_is_digit(scanner.peek_next(s1)) {
            True -> {
              let #(_, n) = scanner.advance(s1)
              let #(frac, n2) = collect_dec_part(n, [])
              #(True, frac, n2)
            }
            False -> #(False, [], s1)
          }
        _ -> #(False, [], s1)
      }
      let #(has_exp, s3) = case scanner.peek(s2) {
        Some("e") | Some("E") -> parse_exponent(s2)
        _ -> #(False, s2)
      }
      use s4 <- result.try(reject_identifier_after_number(s3))
      let raw = raw_between(start, s3)
      let clean = scanner.clean_underscores(raw)
      let as_int = case has_dot || has_exp || string.contains(clean, "+") {
        True -> None
        False ->
          // MACABRE DELTA: the i64 range check is a javascript constraint;
          // python ints are arbitrary precision like erlang's, so skip it.
          case int.parse(clean) {
            Ok(v) -> Some(v)
            Error(_) -> None
          }
      }
      let as_float = parse_float_number(clean, as_int)
      Ok(#(Some(document.new_number_unchecked(raw, as_int, as_float)), s4))
    }
  }
}

fn reject_identifier_after_number(s: Scanner) -> Result(Scanner, KdlError) {
  case scanner.peek(s) {
    Some(ch) ->
      case scanner.is_identifier_char(ch) && ch != "." {
        True -> Error(scanner.make_error(s, error.InvalidNumber))
        False -> Ok(s)
      }
    None -> Ok(s)
  }
}

fn parse_float_number(clean: String, as_int: Option(Int)) -> Option(Float) {
  case float.parse(clean) {
    Ok(v) -> Some(v)
    Error(_) ->
      case as_int {
        Some(v) -> Some(int.to_float(v))
        None -> parse_exponent_float(clean)
      }
  }
}

fn parse_exponent_float(clean: String) -> Option(Float) {
  case split_exponent(string.to_graphemes(clean), []) {
    None -> None
    Some(#(base, exponent)) -> {
      case parse_float_base(base), parse_exponent_int(exponent) {
        Some(base_float), Some(exp_int) ->
          case power_of_ten(exp_int) {
            Some(factor) ->
              Some(case exp_int < 0 {
                True -> base_float /. factor
                False -> base_float *. factor
              })
            None -> None
          }
        _, _ -> None
      }
    }
  }
}

fn split_exponent(
  chars: List(String),
  rev_base: List(String),
) -> Option(#(String, String)) {
  case chars {
    [] -> None
    [ch, ..rest] ->
      case ch == "e" || ch == "E" {
        True ->
          Some(#(rev_base |> list.reverse |> scanner.join, scanner.join(rest)))
        False -> split_exponent(rest, [ch, ..rev_base])
      }
  }
}

fn parse_float_base(base: String) -> Option(Float) {
  case float.parse(base) {
    Ok(v) -> Some(v)
    Error(_) ->
      case int.parse(base) {
        Ok(v) -> Some(int.to_float(v))
        Error(_) -> None
      }
  }
}

fn parse_exponent_int(exponent: String) -> Option(Int) {
  case int.parse(string.remove_prefix(exponent, "+")) {
    Ok(v) -> Some(v)
    Error(_) -> None
  }
}

fn power_of_ten(exponent: Int) -> Option(Float) {
  let magnitude = case exponent < 0 {
    True -> 0 - exponent
    False -> exponent
  }
  case magnitude > 308 {
    True -> None
    False ->
      case float.power(10.0, of: int.to_float(magnitude)) {
        Ok(v) -> Some(v)
        Error(_) -> None
      }
  }
}

fn decimal_int_fits_i64(clean: String) -> Bool {
  let negative = string.starts_with(clean, "-")
  let unsigned =
    clean
    |> string.remove_prefix("-")
    |> string.remove_prefix("+")
    |> strip_leading_zeros
  let digits = string.to_graphemes(unsigned)
  let len = list.length(digits)
  case len {
    0 -> True
    n if n < 19 -> True
    n if n > 19 -> False
    _ ->
      digits_less_or_equal(
        digits,
        string.to_graphemes(case negative {
          True -> "9223372036854775808"
          False -> "9223372036854775807"
        }),
      )
  }
}

fn strip_leading_zeros(value: String) -> String {
  let stripped = strip_leading_zero_chars(string.to_graphemes(value))
  case stripped {
    [] -> "0"
    _ -> scanner.join(stripped)
  }
}

fn strip_leading_zero_chars(chars: List(String)) -> List(String) {
  case chars {
    ["0", ..rest] -> strip_leading_zero_chars(rest)
    _ -> chars
  }
}

fn digits_less_or_equal(left: List(String), right: List(String)) -> Bool {
  case left, right {
    [], [] -> True
    [l, ..ls], [r, ..rs] -> {
      let lc = scanner.codepoint(l)
      let rc = scanner.codepoint(r)
      case lc < rc {
        True -> True
        False ->
          case lc > rc {
            True -> False
            False -> digits_less_or_equal(ls, rs)
          }
      }
    }
    _, _ -> False
  }
}

fn option_is_digit(ch: Option(String)) -> Bool {
  case ch {
    Some(c) -> scanner.is_ascii_digit(c)
    None -> False
  }
}

fn collect_dec_part(s: Scanner, acc: List(String)) -> #(List(String), Scanner) {
  case scanner.peek(s) {
    Some("_") -> {
      let #(_, n) = scanner.advance(s)
      collect_dec_part(n, ["_", ..acc])
    }
    Some(ch) ->
      case scanner.is_ascii_digit(ch) {
        True -> {
          let #(_, n) = scanner.advance(s)
          collect_dec_part(n, [ch, ..acc])
        }
        False -> #(list.reverse(acc), s)
      }
    _ -> #(list.reverse(acc), s)
  }
}

fn parse_exponent(s: Scanner) -> #(Bool, Scanner) {
  let #(_, s1) = scanner.advance(s)
  let s2 = case scanner.peek(s1) {
    Some("+") | Some("-") -> {
      let #(_, n) = scanner.advance(s1)
      n
    }
    _ -> s1
  }
  let #(digits, s3) = collect_dec_part(s2, [])
  case digits {
    [] -> #(False, s)
    _ -> #(True, s3)
  }
}

fn raw_between(start: Scanner, end: Scanner) -> String {
  take_range(start.chars, start.pos, end.pos - start.pos) |> scanner.join
}

fn take_range(chars: List(String), start: Int, count: Int) -> List(String) {
  chars |> list.drop(start) |> list.take(count)
}
