" Editing whole columns (in all lines) of delimiter separated values.

" Literal separator for joining fields (the option is a pattern).
func! s:Sep()
    let l:delim = dsv#common#get_opt('delim')
    return l:delim ==# '\t' ? "\t" : l:delim
endfunc

" Index of the field under the cursor.
func! s:Index()
    let l:before = strpart(getline('.'), 0, col('.') - 1)
    return len(split(l:before, dsv#common#get_opt('delim'), 1)) - 1
endfunc

" Replace every line by Edit(fields) joined again. Lines are left alone when
" Edit returns v:null. The cursor goes to the start of field <index>.
func! s:Apply(Edit, index)
    let l:delim = dsv#common#get_opt('delim')
    let l:sep = s:Sep()
    for l:lnum in range(1, line('$'))
        let l:line = getline(l:lnum)
        let l:fields = a:Edit(split(l:line, l:delim, 1))
        if l:fields isnot v:null && join(l:fields, l:sep) !=# l:line
            call setline(l:lnum, join(l:fields, l:sep))
        endif
    endfor
    let l:fields = split(getline('.'), l:delim, 1)
    let l:before = join(slice(l:fields, 0, a:index), l:sep) . (a:index > 0 ? l:sep : '')
    call cursor(line('.'), len(l:before) + 1)
endfunc

func! dsv#edit#Delete()
    let l:i = s:Index()
    call s:Apply({f -> l:i < len(f) ? slice(f, 0, l:i) + slice(f, l:i + 1) : v:null}, l:i)
endfunc

" Insert an empty column before (offset 0) or after (offset 1) the current one.
func! dsv#edit#Insert(offset)
    let l:i = s:Index() + a:offset
    call s:Apply({f -> l:i <= len(f) ? slice(f, 0, l:i) + [''] + slice(f, l:i) : v:null}, l:i)
endfunc

" Swap the current column with its neighbour (dir = -1 left, 1 right).
func! dsv#edit#Move(dir)
    let l:i = s:Index()
    let l:j = l:i + a:dir
    if l:j < 0
        return
    endif
    let l:Swap = {f -> l:j < len(f) ? map(copy(f), {k, v -> k == l:i ? f[l:j] : k == l:j ? f[l:i] : v}) : v:null}
    call s:Apply(l:Swap, l:j)
endfunc

func! dsv#edit#Map()
    nnoremap <silent> <buffer> <C-k>d :call dsv#edit#Delete()<CR>
    nnoremap <silent> <buffer> <C-k>i :call dsv#edit#Insert(0)<CR>
    nnoremap <silent> <buffer> <C-k>a :call dsv#edit#Insert(1)<CR>
    nnoremap <silent> <buffer> <C-k><Left> :call dsv#edit#Move(-1)<CR>
    nnoremap <silent> <buffer> <C-k><Right> :call dsv#edit#Move(1)<CR>
endfunc
