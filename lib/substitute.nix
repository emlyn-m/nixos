# Swap @name@ placeholders for values (usually store paths) in every string of a
# parsed JSON value. Done after fromJSON because fromJSON rejects strings that
# carry store-path context.
subs:
let
  from = map (n: "@${n}@") (builtins.attrNames subs);
  to = builtins.attrValues subs;
  go =
    v:
    if builtins.isString v then
      builtins.replaceStrings from to v
    else if builtins.isAttrs v then
      builtins.mapAttrs (_: go) v
    else if builtins.isList v then
      map go v
    else
      v;
in
go
