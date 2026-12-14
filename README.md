# vim-tsv

A Vim plugin for viewing and editing TSV and CSV files. It aligns visible
columns without changing the file, keeps header rows visible while scrolling,
and provides mappings for navigating and editing columns.

> **Note:** This plugin was written largely with the help of AI coding
> assistants.

## Installation

Clone the repository into a Vim package directory:

```sh
git clone https://github.com/coldfix/vim-tsv.git ~/.vim/pack/plugins/start/vim-tsv
```

Enable filetype plugins in your vimrc:

```vim
filetype plugin on
```

The plugin requires Vim with Vim9 script, popup windows, text properties, and
variable tab stops.

## Usage

Open a `.tsv` or `.csv` file. CSV files use either commas or semicolons,
detected from the first 100 lines. Fields are split on the delimiter; quoted
delimiters and multiline CSV fields are not treated specially.

In normal mode:

| Mapping                        | Action                                                   |
| ---                            | ---                                                      |
| `<Tab>` / `<S-Tab>`            | Move to the next / previous field on the current line    |
| `<C-k>d`                       | Delete the current column                                |
| `<C-k>i` / `<C-k>a`            | Insert an empty column before / after the current column |
| `<C-k><Left>` / `<C-k><Right>` | Move the current column left / right                     |

Column edits apply to all lines. Use `:DsvHeaderLines N` to set the number of
header lines for the current buffer, or `:DsvHeaderLines 0` to disable the
header. The default is one line.

## Tests

Run the test suite with:

```sh
./test/run.sh
```
