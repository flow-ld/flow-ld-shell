# Flow-LD shell engine

An engine for **Flow-LD flows**: JSON descriptions of dataflow pipelines,
whose building blocks run shell commands, read and write files, evaluate
[jq](https://jqlang.github.io/jq/) filters, and run other flows, including
flows computed at run time by jq filters.

This repository contains `flow-ld`, an engine implementing the
[Flow-LD specification](https://github.com/flow-ld/flow-ld-spec) (version 0.4) in POSIX `sh` and jq. Other
engines may follow. The specification and its conformance suite are in
[`flow-ld-spec`](https://github.com/flow-ld/flow-ld-spec); the jq library for writing filters and flows is
[`flow-ld-jq`](https://github.com/flow-ld/flow-ld-jq).

Flow-LD was called **async-jq** up to version 0.2.0. This repository was
`miguel76/async-jq-shell`, then `miguel76/flow-ld-shell`; in December 2026 it
moved to the `flow-ld` organization (`flow-ld/flow-ld-shell`). In 0.3.1 the
specification and the test suite moved to `flow-ld-spec`, with their
history, and in 0.4.0 the jq library moved to `flow-ld-jq`: the engine no
longer provides it (filters import it as a package). Version 0.3.0 renamed the command (`flow-ld`), the library
(`import "flow-ld" as fl;`) and the test variable (`FLOW_LD`), without
keeping the old names (see [Versioning](#versioning)).

```json
{
  "type": "Cascade",
  "subflows": [
    {"type": "Shell", "cmd": "wc -l"},
    {"type": "Jq", "filter_code": "\"\\(.) lines\""}
  ]
}
```

```bash
$ printf 'a\nb\nc\n' | jq -Rs . | flow-ld --stdin count.json
"3 lines"
```

## Requirements

A POSIX `sh` (e.g. `dash`, `bash`, `zsh`), [jq](https://jqlang.github.io/jq/)
1.7, and the usual POSIX utilities (`mktemp`, `readlink`, `sed`, `cat`, ...).

## Installation

No build is needed: run `bin/flow-ld` from a clone of this repository. To
have it in your `PATH`, link it (the engine finds its `lib/` directory through
the link):

```bash
ln -s "$PWD/bin/flow-ld" ~/.local/bin/flow-ld
```

In a project, it can be installed with [jqpm](https://github.com/miguel76/jqpm),
which links the command as `jq_modules/.bin/flow-ld`:

```bash
jqpm add flow-ld/flow-ld-shell@^0.4.0
jqpm exec flow-ld flow.json      # or: jq_modules/.bin/flow-ld -L jq_modules flow.json
```

`jqpm exec` sets `JQ_LIBRARY_PATH` to `jq_modules`, so that the jq filters
run by the flows can also import the other packages installed with jqpm (see
the `-L` option below).

## Usage

```
flow-ld [--input JSON | --stdin] [--named NAME=JSON]... [--envelope] [-L DIR]... (<flow.json> | --flow JSON)
```

Runs the flow in the flow document `<flow.json>` (relative paths in it being
relative to the document's directory), or the flow given with `--flow`
(relative paths being relative to the current directory).

On success it prints the result (as JSON) on stdout and exits with 0. On
failure it prints `Error: ...` on stderr and exits with 1. Debug messages of
the jq filters go to stderr.

| Option | Meaning |
|---|---|
| `--flow JSON` | the flow to run, given in place of a flow document |
| `--input JSON` | the input of the flow (default: `null`) |
| `--stdin` | read the input of the flow (exactly one JSON value) from stdin |
| `--named NAME=JSON` | bind the named input `NAME` (can be repeated) |
| `--envelope` | print the outcome as an envelope, `{"result": ...}` or `{"error": ...}`, on stdout (the exit status is still 1 on error) |
| `-L DIR`, `--library-path DIR` | add `DIR` to the jq search path of the filters, as jq's `-L` (can be repeated) |
| `-h`, `--help` | show the help |

| Environment variable | Meaning |
|---|---|
| `JQ_LIBRARY_PATH` | colon-separated directories added to the jq search path of the filters, after the `-L` ones (directories that don't exist are skipped); set by `jqpm exec` |

### Writing flows in jq

Flows are plain JSON, so they can also be computed by jq filters (run with a
`Jq` flow, then an `Exec`), for instance using the constructors of the
[`flow-ld-jq`](https://github.com/flow-ld/flow-ld-jq) library, installed with
jqpm (`jqpm add flow-ld/flow-ld-jq`) and found through `jqpm exec` or `-L jq_modules`:

```jq
import "flow-ld/flow-ld-jq" as fl;
fl::cascade([
    fl::fetch("./data.json"),          # paths are made absolute
    fl::for_each(fl::jq_ref("./item.jq"); true; true)
])
```

See the [specification](https://github.com/flow-ld/flow-ld-spec/blob/v0.4.0/SPEC.md) for the operators and the filter context.

## Implementation notes

### How flows run

- `lib/to-shell.jq` checks a whole flow (an invalid flow fails with a `flow`
  error before anything runs) and compiles it into POSIX shell code: the
  composition and control operators become shell structure, and the other
  operators calls to the functions in `lib/runtime.sh`.
- Each compiled flow reads its input as JSON text from the shell variable
  `$__in`, and its named inputs from a JSON *scope file* (whose path is in
  `$__scope`); it prints the value of its outcome and exits with status 0
  for a result, 1 for an error.
- `Exec` loads (or reads from its named input `flow`) a flow and compiles it
  at run time.
- `Parallel` and parallel `ForEach` run their subflows as background jobs,
  and collect their outcomes from files.
- Temporary files (scope files, `MakeFile` without a location, ...) live in
  a directory removed at the end of the run.

### Shell commands

- The command runs with `eval`, in a subshell of the engine, in the
  directory where `flow-ld` was started: use `resolve_file` in jq filters to
  build absolute paths.
- Its stdin is the flow's input (serialized according to `input_format`), or
  `/dev/null` if the input is `null`. Its stderr is the engine's.
- Its stdout is captured with a command substitution, which removes trailing
  newlines.

### jq filters

- Filters run with the jq search path: the `-L` directories, then
  `JQ_LIBRARY_PATH`, then jq's default search path. The engine's own `lib/`
  is not on it.
- Named inputs are bound as `$name` variables with `--argjson` when their
  JSON text is at most 100 KB, up to 1 MB in total (command-line arguments
  are limited in size). All of them are in the filter's context (the
  filter's directory and the named inputs, see the specification), given as
  `--slurpfile __flow_ld <file>`.
- `lib/paths.jq` holds the engine's path functions; they duplicate those of
  `flow-ld-jq`.

### Command-line size limits

Data that can be large (flows, inputs, results, named inputs, error
messages) is passed to `jq` on stdin or through files, never as a
command-line argument, so it is not subject to the operating system's limit
on the size of an argument (128 KB on Linux). The only exceptions are the
named inputs bound as `$name` variables (see above) and the options given to
`flow-ld` itself.

## Tests

The engine is tested with the conformance suite of the specification it
implements, from [`flow-ld-spec`](https://github.com/flow-ld/flow-ld-spec) at the tag set in
`.github/workflows/tests.yml` (`SPEC_VERSION`). To run it locally:

```bash
git clone --branch v0.4.0 https://github.com/flow-ld/flow-ld-spec ../flow-ld-spec
FLOW_LD="$PWD/bin/flow-ld" ../flow-ld-spec/tests/run.sh            # all the cases
FLOW_LD="$PWD/bin/flow-ld" ../flow-ld-spec/tests/run.sh parallel   # the cases whose name contains "parallel"
```

## Possible improvements

- `FunctionCall`, functions and modules (see the specification, "Future extensions").
- Module references in paths (e.g. to packages installed with jqpm), and
  remote resources (URLs) for `Fetch` and `Exec`.
- A `bytes` format (base64-encoded strings) for binary data, `json_seq` and
  `lines` formats.
- Named inputs for shell commands (e.g. as environment variables).
- Capturing the stderr of failing shell commands into the error, as is done
  for jq filters.
- Running the assignments of a `Let` concurrently (the spec allows it; they
  currently run in order).
- A limit on the number of concurrent jobs for `Parallel` and `ForEach`.

## Versioning

Flow-LD and this engine are at 0.x versions. Until 1.0, **backward
compatibility is not guaranteed**: any release may change the flow format,
the filter context or the command line, with a new minor version (0.x.0), and no
deprecated aliases or compatibility layers are kept. Users pin a version
(e.g. with jqpm's lock file) and update their flows when they upgrade.

## License

MIT, see [`LICENSE`](LICENSE). Releases up to v0.3.0 were published under GPL-2.0.
