" Set defaults
if !exists('g:tsv_tabstop_min')
    let g:tsv_tabstop_min   = 4
endif
if !exists('g:tsv_tabstop_pad')
    let g:tsv_tabstop_pad   = 3
endif
if !exists('g:tsv_tabstop_align')
    let g:tsv_tabstop_align = 2
endif
if !exists('g:tsv_use_python')
    if has('python3')
        let g:tsv_use_python = 1
    else
        let g:tsv_use_python = 0
    endif
endif
if !exists('g:tsv_extra_lines')
    " Number of lines before/after the currently displayed range to include
    " into tabstop calculations. Meaning
    "   -1:     use whole file
    "   0:      use just the lines displayed in the current window
    "   N > 0:  use N lines above/below current window
    let g:tsv_preview_lines = 0
endif

" TODO:
" - [ ] delete column(s): d[n]c
" - [ ] cycle column <Tab>/<S-Tab>
" - [ ] cycle rows <Enter>/<S-Enter>
" - [ ] show header -> csv.vim
" - [ ] auto-close header (BufWinLeave?)
" - [ ] add variables to selectively enable autocommands
" - [ ] how to handle CSV? -> BufReadCmd,FileReadCmd,BufWriteCmd,FileWriteCmd
" - [ ] auto determine initial Delim
" - [ ] compute tabstops only on viewed range (line('w0'), line('w$'))
" - [ ] check for python/pandas existence
" - [ ] vertical index

if !g:tsv_use_python
    func! tsv#SetTabs()
        " echom "SetTabs()"
        let l:counts = []
        let l:lines = getline(1, line('$'))
        for l:line in l:lines
            let l:items = split(l:line, b:tsv_delim, 1)
            for l:i in range(len(l:items))
                let l:len = strdisplaywidth(l:items[l:i]) + g:tsv_tabstop_pad
                let l:len = float2nr(ceil(1.0 * l:len / g:tsv_tabstop_align)) * g:tsv_tabstop_align
                let l:len = max([l:len, g:tsv_tabstop_min])
                if l:i >= len(l:counts)
                    call add(l:counts, l:len)
                else
                    let l:counts[l:i] = max([l:counts[l:i], l:len])
                endif
            endfor
        endfor
        let &l:vartabstop = join(l:counts, ",")
    endfunc
else
py3 << EOF
import vim
import pandas as pd
import io

v_line = vim.Function('line')


def get_var(name, default):
    try:
        return vim.current.buffer.vars[name]
    except KeyError:
        return vim.vars.get(name, default)

def SetTabs():
    extra_lines = get_var('tsv_extra_lines', 0)
    tabstop_min = get_var('tsv_tabstop_min', 4)
    tabstop_pad = get_var('tsv_tabstop_pad', 3)
    tabstop_align = get_var('tsv_tabstop_align', 2)

    line_first = 0
    line_last = -1
    if extra_lines >= 0:
        line_first = v_line('w0') - extra_lines - 1
        line_last = v_line('w$') + extra_lines

    fobj = io.StringIO("\n".join(
        vim.current.buffer[max(0, line_first):line_last]))

    df = pd.read_table(fobj, dtype=str, keep_default_na=False, header=None)
    widths = pd.Series([col.apply(vim.strwidth).max() for _, col in df.items()])
    widths = widths + tabstop_pad
    widths = widths + (widths % -tabstop_align)
    widths = widths.clip(lower=tabstop_min)

    vim.current.buffer.options['vartabstop'] = \
        ','.join(map(str, widths)).encode('utf-8')
EOF

    func! tsv#SetTabs()
        py3 SetTabs()
    endfunc
endif

func! tsv#Header(num=1)
    noautocmd setl scrollopt=hor scrollbind cursorbind nowrap
    noautocmd above split
    noautocmd exe "resize " . a:num
    noautocmd let &l:stl="%#Normal#" . repeat("_", winwidth(0))
    noautocmd setl scrollopt=hor scrollbind cursorbind nowrap winfixheight
    call feedkeys("")
endfunc
