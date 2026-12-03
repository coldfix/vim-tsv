" Set defaults

function s:set_var(name, value)
    if !exists(a:name)
        execute "let " . a:name . " = a:value"
    endif
endfunction

call s:set_var('g:tsv_delim', '\t')
call s:set_var('g:tsv_header_lines', 1)
call s:set_var('g:tsv_tabstop_min', 4)
call s:set_var('g:tsv_tabstop_pad', 3)
call s:set_var('g:tsv_tabstop_align', 2)
" call s:set_var('g:tsv_use_python', has('python3'))
call s:set_var('g:tsv_use_python', 0)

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

function! tsv#get_var(name, default)
    if exists('b:' . a:name)
        execute "return b:" . a:name
    elseif exists('g:' . a:name)
        execute "return g:" . a:name
    else
        return a:default
    endif
endfunction

if !g:tsv_use_python
    func! tsv#SetTabs()
        let l:counts = []
        let l:lines = getline(1, line('$'))
        for l:line in l:lines
            let l:items = split(l:line, g:tsv_delim, 1)
            for l:i in range(len(l:items))
                let l:len = strdisplaywidth(l:items[l:i]) + g:tsv_tabstop_pad
                let l:len = float2nr(ceil(1.0 * l:len / g:tsv_tabstop_align)) * g:tsv_tabstop_align
                let l:len = max([l:len, g:tsv_tabstop_min])
                if l:i >= len(l:counts)
                    call add(l:counts, l:len)
                elseif l:counts[l:i] < l:len
                    let l:counts[l:i] = l:len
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
    tsv_tabstop_min = get_var('tsv_tabstop_min', 4)
    tsv_tabstop_pad = get_var('tsv_tabstop_pad', 3)
    tsv_tabstop_align = get_var('tsv_tabstop_align', 2)

    fobj = io.StringIO("\n".join((vim.current.buffer)))
    df = pd.read_table(fobj, dtype=str, keep_default_na=False, header=None)
    widths = pd.Series([col.apply(vim.strwidth).max() for _, col in df.items()])
    widths = widths + tsv_tabstop_pad
    widths = widths + (widths % -tsv_tabstop_align)
    widths = widths.clip(lower=tsv_tabstop_min)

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
