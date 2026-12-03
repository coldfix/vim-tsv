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

" TODO:
" - [ ] delete column(s): d[n]c
" - [ ] cycle column <Tab>/<S-Tab>
" - [ ] cycle rows <Enter>/<S-Enter>
" - [ ] show header -> csv.vim
" - [ ] auto-close header (BufWinLeave?)
" - [ ] add variables to selectively enable autocommands
" - [ ] how to handle CSV? -> BufReadCmd,FileReadCmd,BufWriteCmd,FileWriteCmd
" - [ ] auto determine initial Delim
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

    func! tsv#SetTabs()
        let l:counts = []
        let l:lines = getline(line('w0'), line('w$'))
        if len(win_findbuf(bufnr('%'))) > 1
            let l:hdr = get(b:, 'tsv_header_lines', g:tsv_header_lines)
            if line('w0') > 1
                let l:lines = getline(1, l:hdr) + l:lines
            endif
        endif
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
        let l:new = join(l:counts, ",")
        if l:new !=# &l:vartabstop
            let &l:vartabstop = l:new
        endif
    endfunc

func! tsv#Header(num=1)
    noautocmd exe "above " . a:num . " split"
    setl scrollopt=hor scrollbind cursorbind nowrap
    " noautocmd 1
    let &l:stl="%#Normal#" . repeat("_", winwidth(0))
    noautocmd wincmd p
    setl scrollopt=hor scrollbind cursorbind nowrap
    call feedkeys("")
endfunc
