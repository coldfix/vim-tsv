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
        let l:counts = []
        let l:lines = getline(line('w0'), line('w$'))
        if line('w0') > 1
            let l:hdr = get(b:, 'tsv_header_lines', g:tsv_header_lines)
            if l:hdr > 0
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

" The header is a popup window overlaying the top rows of the window. It can
" not be focused, and is closed together with the window it belongs to.
func! tsv#CloseHeader(winid=win_getid())
    let l:popup = getwinvar(a:winid, 'tsv_popup', 0)
    if l:popup
        call popup_close(l:popup)
        call setwinvar(a:winid, 'tsv_popup', 0)
    endif
endfunc

func! tsv#Header()
    if win_gettype() ==# 'popup' || &filetype !=# 'tsv'
        return
    endif
    let l:num = get(b:, 'tsv_header_lines', g:tsv_header_lines)
    if l:num <= 0 || line('w0') <= l:num
        call tsv#CloseHeader()
        return
    endif
    let [l:row, l:col] = win_screenpos(0)
    let l:opts = {
        \ 'line': l:row, 'col': l:col, 'pos': 'topleft',
        \ 'minwidth': winwidth(0), 'maxwidth': winwidth(0),
        \ 'minheight': l:num, 'maxheight': l:num,
        \ 'firstline': 1, 'wrap': 0, 'scrollbar': 0, 'zindex': 50,
        \ }
    let l:popup = get(w:, 'tsv_popup', 0)
    if l:popup && !empty(popup_getpos(l:popup))
        call popup_setoptions(l:popup, l:opts)
    else
        let l:popup = popup_create(bufnr('%'), l:opts)
        let w:tsv_popup = l:popup
    endif
    call setwinvar(l:popup, '&vartabstop', &l:vartabstop)
    call setwinvar(l:popup, '&list', &l:list)
    call setwinvar(l:popup, '&number', &l:number)
    call setwinvar(l:popup, '&numberwidth', &l:numberwidth)
    call win_execute(l:popup, 'call winrestview({"leftcol": ' . winsaveview().leftcol . '})')
endfunc

func! tsv#Refresh()
    call tsv#SetTabs()
    call tsv#Header()
endfunc
