setlocal nowrap
setlocal list

" TODO:
" - [x] execute on each edit
" - [x] execute on startup
" - [x] display tab character (set list) right before next column
"       -> "listchars=tab:xyz"
" - [x] proper split
" - [x] strlen -> strdisplaywidth
" - [ ] delete column(s): d[n]c
" - [ ] cycle column <Tab>/<S-Tab>
" - [ ] cycle rows <Enter>/<S-Enter>
" - [ ] show header -> csv.vim
" - [ ] add variables to selectively enable autocommands
" - [ ] how to handle CSV? -> BufReadCmd,FileReadCmd,BufWriteCmd,FileWriteCmd
" - [ ] auto determine initial Delim

let g:tabMin   = 4
let g:tabPad   = 3
let g:tabAlign = 2
let b:Delim    = "\t"

setlocal listchars=tab:·\ \|

" echom "Startup"

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv call SetTabs()
    autocmd BufEnter <buffer> call SetTabs()
    autocmd BufRead <buffer> call SetTabs()
    autocmd TextChanged <buffer> call SetTabs()
    autocmd TextChangedI <buffer> call SetTabs()

     " autocmd BufEnter <buffer> echom "BufEnter"
     " autocmd BufRead <buffer> echom "BufRead"
     " autocmd TextChanged <buffer> echom "TextChanged"
     " autocmd TextChangedI <buffer> echom "TextChangedI"
augroup END


let g:slow_tsv = 0
if g:slow_tsv
    func! SetTabs()
        " echom "SetTabs()"
        let l:counts = []
        let l:lines = getline(1, line('$'))
        for l:line in l:lines
            let l:items = split(l:line, b:Delim, 1)
            for l:i in range(len(l:items))
                let l:len = strdisplaywidth(l:items[l:i]) + g:tabPad
                let l:len = float2nr(ceil(1.0 * l:len / g:tabAlign)) * g:tabAlign
                let l:len = max([l:len, g:tabMin])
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
import numpy as np
import pandas as pd
import io

def get_var(name, default):
    try:
        return vim.current.buffer.vars[name]
    except KeyError:
        return vim.vars.get(name, default)

def SetTabs():
    tabMin = get_var('tabMin', 4)
    tabPad = get_var('tabPad', 3)
    tabAlign = get_var('tabAlign', 2)

    fobj = io.StringIO("\n".join((vim.current.buffer)))
    df = pd.read_table(fobj, dtype=str, keep_default_na=False, header=None)
    widths = pd.Series([col.apply(vim.strwidth).max() for _, col in df.items()])
    widths = widths + tabPad
    widths = widths + (widths % -tabAlign)
    widths = widths.clip(lower=tabMin)

    vim.current.buffer.options['vartabstop'] = \
        ','.join(map(str, widths)).encode('utf-8')
EOF

    func! SetTabs()
        py3 SetTabs()
    endfunc
endif

func! Header(num=1)
    noautocmd exe "above " . a:num . " split"
    setl scrollopt=hor scrollbind cursorbind nowrap
    " noautocmd 1
    let &l:stl="%#Normal#" . repeat("_", winwidth(0))
    noautocmd wincmd p
    setl scrollopt=hor scrollbind cursorbind nowrap
    call feedkeys("")
endfunc

call Header(1)
