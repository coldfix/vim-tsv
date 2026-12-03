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
        if exists('w:tsv_owner')
            return
        endif
        let l:counts = []
        let l:lines = getline(line('w0'), line('w$'))
        if s:has_header()
            let l:lines = getline(1, get(b:, 'tsv_header_lines', g:tsv_header_lines)) + l:lines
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

func! s:has_header()
    return exists('w:tsv_header') && win_id2win(w:tsv_header) > 0
endfunc

" The header is a small split above the window. It is bounced out of
" (see tsv#HeaderEnter) and closed together with its owner window.
func! tsv#Header(num=1)
    if s:has_header() && getwinvar(w:tsv_header, 'tsv_owner') == win_getid()
        return
    endif
    let l:owner = win_getid()
    noautocmd exe "above " . a:num . " split"
    let w:tsv_owner = l:owner
    unlet! w:tsv_header
    setl scrollopt=hor scrollbind nowrap winfixheight nocursorline
    let &l:stl = "%#Normal#" . repeat("_", winwidth(0))
    call cursor(1, 1)
    let l:header = win_getid()
    noautocmd call win_gotoid(l:owner)
    let w:tsv_header = l:header
    setl scrollopt=hor scrollbind nowrap
endfunc

func! tsv#HeaderEnter()
    if exists('w:tsv_owner') && win_id2win(w:tsv_owner) > 0
        noautocmd call win_gotoid(w:tsv_owner)
    endif
endfunc

func! s:close_win(id, ...)
    if win_id2win(a:id) == 0
        return
    endif
    if winnr('$') == 1
        quit
    else
        call win_execute(a:id, 'close')
    endif
endfunc

func! tsv#OnWinClosed(id)
    let l:header = getwinvar(a:id, 'tsv_header', 0)
    if l:header && getwinvar(l:header, 'tsv_owner') == a:id
        call timer_start(0, function('s:close_win', [l:header]))
    endif
endfunc

func! tsv#CheckHeader()
    if s:has_header() && &filetype !=# 'tsv'
        call timer_start(0, function('s:close_win', [w:tsv_header]))
        unlet w:tsv_header
    endif
endfunc
