-module(kdleam_file_ffi).
-export([list_dir/1, read_file/1, sha256_hex/1]).

list_dir(Path) ->
    case file:list_dir(binary_to_list(Path)) of
        {ok, Names} -> {ok, [unicode:characters_to_binary(Name) || Name <- Names]};
        {error, Reason} -> {error, Reason}
    end.

read_file(Path) ->
    file:read_file(binary_to_list(Path)).

sha256_hex(Bin) ->
    Digest = crypto:hash(sha256, Bin),
    Hex = list_to_binary([io_lib:format("~2.16.0b", [B]) || <<B>> <= Digest]),
    Hex.
