" Set defaults
if !exists('g:tabMin')
    let g:tabMin   = 4
endif
if !exists('g:tabPad')
    let g:tabPad   = 3
endif
if !exists('g:tabAlign')
    let g:tabAlign = 2
endif
if !exists('g:tsv_use_python')
    if has('python3')
        let g:tsv_use_python = 1
    else
        let g:tsv_use_python = 0
    endif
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

    func! tsv#SetTabs()
        py3 SetTabs()
    endfunc
endif

func! tsv#Header(num=1)
    noautocmd exe "above " . a:num . " split"
    setl scrollopt=hor scrollbind cursorbind nowrap
    " noautocmd 1
    let &l:stl="%#Normal#" . repeat("_", winwidth(0))
    noautocmd wincmd p
    setl scrollopt=hor scrollbind cursorbind nowrap
    call feedkeys("")
endfunc

