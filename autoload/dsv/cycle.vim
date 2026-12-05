" Byte columns (1-based) at which the fields of <line> start.
func! s:FieldStarts(line)
    let l:delim = dsv#common#get_opt('delim')
    let l:starts = [1]
    let l:end = matchend(a:line, l:delim)
    while l:end > 0
        call add(l:starts, l:end + 1)
        let l:end = matchend(a:line, l:delim, l:end)
    endwhile
    return l:starts
endfunc

" Move the cursor to the next (dir = 1) or previous (dir = -1) field of the
" current line, wrapping around.
func! dsv#cycle#Move(dir)
    let l:starts = s:FieldStarts(getline('.'))
    let l:col = col('.')
    let l:cur = len(filter(copy(l:starts), {_, v -> v <= l:col})) - 1
    let l:target = l:starts[(l:cur + a:dir) % len(l:starts)]
    call cursor(line('.'), l:target)
endfunc

func! dsv#cycle#Map()
    nnoremap <silent> <buffer> <Tab> :call dsv#cycle#Move(1)<CR>
    nnoremap <silent> <buffer> <S-Tab> :call dsv#cycle#Move(-1)<CR>
endfunc
