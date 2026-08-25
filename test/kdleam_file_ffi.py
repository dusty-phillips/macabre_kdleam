import os

from gleam_builtins import EmptyGleamList, Error as GleamError, GleamList, Ok


def _to_gleam_list(items):
    result = EmptyGleamList()
    for item in reversed(items):
        result = GleamList(item, result)
    return result


def list_dir(path):
    try:
        return Ok(_to_gleam_list(sorted(os.listdir(path))))
    except OSError as err:
        return GleamError(err.code if isinstance(err.code, str) else "unknown")


def read_file(path):
    try:
        # newline="" preserves CRLF so hashes match byte-for-byte
        with open(path, "r", encoding="utf-8", newline="") as f:
            return Ok(f.read())
    except OSError as err:
        return GleamError(err.code if isinstance(err.code, str) else "unknown")


def sha256_hex(input: str) -> str:
    import hashlib

    return hashlib.sha256(input.encode("utf-8")).hexdigest()
