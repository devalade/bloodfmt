# bloodfmt

A source formatter for the [Blood](https://github.com/anomalyco/blood) language, written in Blood.

Blood has no `fmt` command yet. `bloodfmt` fixes indentation and spacing and lays out `needs`/`fails` clauses so the code is easy to read, and it never changes what the code means.

```
$ cat area.blood
pub fn area(s:Shape)->u64{
match s{
.Circle(r)=>3*r*r,
.Rect{w,h}=>w*h,
.Empty=>0,
}
}

$ bloodfmt area.blood
formatted area.blood
bloodfmt: 1 checked, 1 formatted, 0 failed

$ cat area.blood
pub fn area(s: Shape) -> u64 {
    match s {
        .Circle(r) => 3 * r * r,
        .Rect { w, h } => w * h,
        .Empty => 0,
    }
}
```

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/devalade/bloodfmt/main/install.sh | sh
```

That is all. You do not need Blood installed to use `bloodfmt`. The script:

1. downloads the prebuilt command for your machine and checks it against the release's SHA-256 list,
2. puts it in `~/.bloodfmt` and links `bloodfmt` into `~/.local/bin`,
3. turns on format-on-save for Neovim and Vim, if you have them.

Run the same line again to update. If `~/.local/bin` is not on your `PATH`, the script tells you the line to add.

Prebuilt downloads exist for:

| Machine | Needs |
|---|---|
| macOS on Apple Silicon | macOS 15 or newer |
| Linux x86-64 | a recent glibc (built on Ubuntu 24.04) |
| Linux arm64 | a recent glibc (built on Ubuntu 24.04) |

On any other machine, or if the download does not run there, the script builds from source, which needs [Blood](https://github.com/anomalyco/blood#get-started) and git. You can also fetch an archive yourself from the [releases page](https://github.com/devalade/bloodfmt/releases).

| Setting | Default | What it does |
|---|---|---|
| `BLOODFMT_VERSION` | `latest` | Version to install, for example `0.1.0`. |
| `BLOODFMT_HOME` | `~/.bloodfmt` | Where bloodfmt is kept. |
| `BLOODFMT_BIN` | `~/.local/bin` | Where the command is linked. |
| `BLOODFMT_EDITORS` | `1` | Set to `0` to leave your editors alone. |
| `BLOODFMT_FROM_SOURCE` | `0` | Set to `1` to build with Blood instead of downloading. |

For example: `curl -fsSL .../install.sh | BLOODFMT_EDITORS=0 sh`.

### By hand, from source

You need Blood installed (built and tested with 0.0.19).

```sh
git clone https://github.com/devalade/bloodfmt
cd bloodfmt
blood build
ln -s "$PWD/bloodfmt" ~/.local/bin/bloodfmt
```

### Uninstall

```sh
rm ~/.local/bin/bloodfmt ~/.config/nvim/plugin/bloodfmt.lua ~/.vim/plugin/bloodfmt.vim
rm -rf ~/.bloodfmt
```

## Use

```
bloodfmt [--check | --stdout] [PATH...]
```

| Command | What it does |
|---|---|
| `bloodfmt src/app.blood` | Rewrites the file in place. |
| `bloodfmt .` | Rewrites every `.blood` file under the folder. Hidden folders, such as the `.blood/` store, are skipped. |
| `bloodfmt --check .` | Changes nothing. Lists the files that need formatting. |
| `bloodfmt --stdout FILE` | Prints the result and leaves the file alone. |
| `bloodfmt < in.blood > out.blood` | With no path, reads stdin and writes stdout. |

Exit status:

| Status | Meaning |
|---|---|
| 0 | Done. With `--check`: nothing needs formatting. |
| 1 | `--check` found files that need formatting. |
| 2 | A file could not be read or written, an option was unknown, or the safety check refused a file. |

## Format on save

### Neovim

The installer copies [`editors/nvim/plugin/bloodfmt.lua`](editors/nvim/plugin/bloodfmt.lua) to `~/.config/nvim/plugin/`, where Neovim loads it by itself. Every `.blood` file is then formatted when you save it.

- `:BloodFmt` formats the current buffer now.
- `vim.g.bloodfmt_on_save = false` in your config turns format-on-save off.

To set it up by hand, copy that file yourself.

### Vim

The installer copies [`editors/vim/plugin/bloodfmt.vim`](editors/vim/plugin/bloodfmt.vim) to `~/.vim/plugin/`.

- `:BloodFmt` formats the current buffer now.
- `let g:bloodfmt_on_save = 0` in your `.vimrc` turns format-on-save off.

In both editors, if `bloodfmt` fails on a file (for example, a string that is never closed), the buffer is saved as you wrote it.

### Other editors

`bloodfmt` with no arguments reads source on stdin and writes the result to stdout. Point your editor's "external formatter" setting at the command `bloodfmt` for `.blood` files.

### Git pre-commit hook

This works whatever editor people use. Save it as `.git/hooks/pre-commit` in your project and make it executable:

```sh
#!/bin/sh
bloodfmt --check . || { echo "run: bloodfmt ."; exit 1; }
```

### CI

```sh
bloodfmt --check .
```

## What it changes

- **Indentation.** 4 spaces for each open `{`, `(` or `[`.
- **Continuation lines.** One more level for a line that carries on the one above: a leading `&&`, `||` or `+`, a `.method()` chain, a `needs`/`fails` clause, or the line after a trailing `=` or `=>`.
- **Spacing.** One space around binary operators, `=`, `->` and `=>`. One space after `,` and `:`. One space inside `{ }`. None inside `( )` and `[ ]`.
- **`needs` and `fails` clauses.** Each one gets a line of its own, and the `{` of the body goes on the line after the last one:

  ```blood
  pub fn load(path: str) -> str
      needs { std.sys.Fs }
      fails { std.sys.IoError }
  {
      std.sys.Fs.read_text(path)?
  }
  ```

  This applies to functions, service operations and layers. A function with no clauses keeps its `{` on the signature line.
- **Clean-up.** Trailing blanks go. Several empty lines become one. Tabs become spaces, CRLF becomes LF, and the file ends with one newline.

## What it leaves alone

Apart from the `needs`/`fails` layout above, `bloodfmt` only changes blanks, indentation and empty lines. Every token stays as written and stays on its own line.

That is on purpose. Blood ends a statement at a line break, and reads `-x` differently from `- x`. Moving code between lines could change the program. The clause layout is the one exception, because Blood reads a signature the same way with those line breaks. So `bloodfmt`:

- does not split long lines or join short ones (clauses aside),
- does not break a one-line block onto several lines,
- does not add or remove `;`, commas or braces,
- does not touch strings, character literals or comments.

A few spacing choices are also kept as you wrote them:

- `<` and `>`, because they can be generics (`Vec<u8>`) or comparisons (`a < b`).
- An operator with a blank on one side only, such as `a -b` or `|x| x + 1`.
- Prefix operators: `-x`, `!ok`.
- `else` or `|` at the start of a line: it is indented as a continuation only if you indented it.
- `requires` and `ensures` clauses, and a `fails E` written without braces.
- Clauses inside `( )`, which belong to a closure type.

Lines you aligned by hand under an opening bracket get plain indentation.

## Safety check

Before it writes a file, `bloodfmt` reads its own output again and compares it with the input. If the tokens differ, or any line break moved other than the clause layout, it writes nothing, reports the file, and exits 2. If you ever see this, please open an issue with the file.

## Develop

```sh
blood test     # run the tests in fmt_tests.blood
blood check    # types and ownership
blood lint
blood build
```

| File | What is in it |
|---|---|
| `lex.blood` | Splits source into tokens. |
| `layout.blood` | Indentation and spacing rules, and the safety check. |
| `main.blood` | The command line. |
| `install.sh` | The installer. |
| `.github/workflows/release.yml` | Builds the Linux downloads when a version tag is pushed. |
| `tools/release-macos.sh` | Builds the macOS download and adds it to the release. |
| `editors/` | Format-on-save plugins for Neovim and Vim. |
| `fmt_tests.blood` | Tests. Each one is an input and the output it must give. |

To change a rule, add a test with the input and the output you want, then make it pass.

### Release

Set the same version in `package.blood` and in `VERSION` in `main.blood`, commit, then push a tag:

```sh
git tag v0.1.0 && git push origin v0.1.0
```

GitHub Actions tests and builds the Linux downloads and publishes the release with its checksums. Then, on an Apple Silicon Mac with the tag checked out, add the macOS download:

```sh
tools/release-macos.sh v0.1.0
```

## Status

Blood is pre-alpha and its syntax still changes, so `bloodfmt` may need updates as the language moves. It has been run over 939 `.blood` files from the Blood repository with no failures, and a second run changes nothing.

## License

[MIT](LICENSE)
