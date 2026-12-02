# Path functions used by the engine (lib/to-shell.jq, lib/runtime.sh).
#
# They duplicate those of the flow-ld-jq library (github.com/flow-ld/flow-ld-jq),
# which filters use; if path resolution grows, both could share a common
# module.

# Removes "", "." and ".." segments from a path.
def normalize:
    startswith("/") as $absolute |
    reduce (split("/")[] | select(. != "" and . != ".")) as $segment ([];
        if $segment != ".." then . + [$segment]
        elif length > 0 and .[-1] != ".." then .[:-1]
        elif $absolute then .
        else . + [".."]
        end
    ) |
    (if $absolute then "/" else "" end) + join("/");

def dirname:
    if test("/") then sub("/[^/]*$"; "") | if . == "" then "/" else . end
    else "."
    end;

def is_url: test("^[A-Za-z][A-Za-z0-9+.-]*://");

# Resolves the path in input against the absolute directory $base (see the
# specification, "Paths"): URLs are kept as they are, absolute paths
# normalized, relative paths made absolute.
def resolve($base):
    if type != "string" then error("invalid path: \(tojson)")
    elif is_url then .
    elif startswith("/") then normalize
    else "\($base)/\(.)" | normalize
    end;
