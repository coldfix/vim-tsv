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
        let l:sig = join([g:tsv_delim, g:tsv_tabstop_pad, g:tsv_tabstop_align, g:tsv_tabstop_min], "|")
        if !exists('b:tsv_cache') || b:tsv_cache_sig !=# l:sig || len(b:tsv_cache) > 20000
            let b:tsv_cache = {}
            let b:tsv_cache_sig = l:sig
        endif
        for l:line in l:lines
            if !has_key(b:tsv_cache, l:line)
                let l:w = []
                for l:item in split(l:line, g:tsv_delim, 1)
                    let l:len = strdisplaywidth(l:item) + g:tsv_tabstop_pad
                    let l:len = float2nr(ceil(1.0 * l:len / g:tsv_tabstop_align)) * g:tsv_tabstop_align
                    call add(l:w, max([l:len, g:tsv_tabstop_min]))
                endfor
                let b:tsv_cache[l:line] = l:w
            endif
            let l:widths = b:tsv_cache[l:line]
            for l:i in range(len(l:widths))
                if l:i >= len(l:counts)
                    call add(l:counts, l:widths[l:i])
                elseif l:counts[l:i] < l:widths[l:i]
                    let l:counts[l:i] = l:widths[l:i]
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
