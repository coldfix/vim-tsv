" Set defaults

function s:set_var(name, value)
    if !exists(a:name)
        execute "let " . a:name . " = a:value"
    endif
endfunction

call s:set_var('g:tsv_delim', '\t')
call s:set_var('g:tsv_tabstop_pad', 3)
call s:set_var('g:tsv_tabstop_align', 2)

func! s:ComputeColumnWidth(text)
    let l:len = strdisplaywidth(a:text) + g:tsv_tabstop_pad
    let l:len = (l:len + (g:tsv_tabstop_align - 1)) / g:tsv_tabstop_align * g:tsv_tabstop_align
    return l:len
endfunction

func! s:ComputeTabStops(lines)
    let l:counts = []
    for l:line in a:lines
        let l:items = split(l:line, g:tsv_delim, 1)
        for l:i in range(len(l:items))
            let l:len = s:ComputeColumnWidth(l:items[l:i])
            if l:i >= len(l:counts)
                call add(l:counts, l:len)
            elseif l:counts[l:i] < l:len
                let l:counts[l:i] = l:len
            endif
        endfor
    endfor
    return l:counts
endfunction

func! tsv#SetTabs()
    let l:lines = getline(1, line('$'))
    let l:counts = s:ComputeTabStops(l:lines)
    let &l:vartabstop = join(l:counts, ",")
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
