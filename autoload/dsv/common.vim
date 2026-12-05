" Option defaults
let s:defaults = {
\   'delim': '\t',
\   'tabstop_pad': 3,
\   'tabstop_align': 2,
\   'header_lines': 1,
\ }

" Option value: b:dsv_<name>, else g:dsv_<name>, else the default.
function! dsv#common#get_opt(name)
    let l:name = 'dsv_' . a:name
    return get(b:, l:name, get(g:, l:name, s:defaults[a:name]))
endfunction

" Padded and aligned display width of each item.
func! s:ColumnWidths(items, pad, align)
    let l:add = a:pad + a:align - 1
    return map(a:items, {_, v -> (strdisplaywidth(v) + l:add) / a:align * a:align})
endfunction

" Column-wise maximum of widths into counts (extended if widths is longer).
def s:MergeMax(counts: list<number>, widths: list<number>)
    var n = len(counts)
    for i in range(min([n, len(widths)]))
        if counts[i] < widths[i]
            counts[i] = widths[i]
        endif
    endfor
    extend(counts, widths[n : ])
enddef

" Column widths per line text, valid for the options in s:cache_opts.
let s:cache = {}
let s:cache_opts = []

" Widths of <line>, cached. The cache is dropped when the options differ or
" when it grows too large.
func! s:LineWidths(line, opts)
    if s:cache_opts !=# a:opts || len(s:cache) > 500
        let s:cache = {}
        let s:cache_opts = a:opts
    endif
    if !has_key(s:cache, a:line)
        let s:cache[a:line] = s:ColumnWidths(split(a:line, a:opts[0], 1), a:opts[1], a:opts[2])
    endif
    return s:cache[a:line]
endfunc

func! dsv#common#ComputeTabStops(lines)
    let l:opts = [dsv#common#get_opt('delim'), dsv#common#get_opt('tabstop_pad'), dsv#common#get_opt('tabstop_align')]
    let l:counts = []
    for l:line in a:lines
        call s:MergeMax(l:counts, s:LineWidths(l:line, l:opts))
    endfor
    return l:counts
endfunction

" First and last line visible in the current window. line('w$') is not valid
" before the first redraw (and can be below line('w0') while scrolling), so
" the window height is used instead.
func! dsv#common#VisibleRange()
    let l:first = line('w0')
    return [l:first, min([l:first + winheight(0) - 1, line('$')])]
endfunc

" Header lines plus the visible lines.
func! dsv#common#VisibleLines(range)
    let [l:first, l:last] = a:range
    let l:header = min([dsv#common#get_opt('header_lines'), l:first - 1])
    return getline(1, l:header) + getline(l:first, l:last)
endfunc

" Everything the stops (and padding) depend on. Includes the window because
" text properties and 'vartabstop' belong to the view of the last refresh.
func! dsv#common#StopsKey(range)
    return [win_getid(), b:changedtick, a:range, dsv#common#get_opt('header_lines'),
                \ dsv#common#get_opt('delim'), dsv#common#get_opt('tabstop_pad'), dsv#common#get_opt('tabstop_align')]
endfunc

" Whether the stops were already computed for <key>.
func! dsv#common#StopsCurrent(key)
    return get(b:, 'dsv_stops_key', []) ==# a:key
endfunc
