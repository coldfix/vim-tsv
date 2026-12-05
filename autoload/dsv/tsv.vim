func! dsv#tsv#SetTabs()
    let l:range = dsv#common#VisibleRange()
    if dsv#common#StopsCurrent(dsv#common#StopsKey(l:range))
        return
    endif
    let l:counts = dsv#common#ComputeTabStops(dsv#common#VisibleLines(l:range))
    let b:dsv_stops = l:counts
    let l:value = join(l:counts, ",")
    if &l:vartabstop !=# l:value
        let &l:vartabstop = l:value
    endif
    let b:dsv_stops_key = dsv#common#StopsKey(l:range)
endfunc

" The characters 'listchars' uses for a tab as [first, fill, last], or
" ['', ' ', ''] when it is not displayed.
func! s:TabChars()
    let l:m = &l:list ? matchlist(&l:listchars, 'tab:\(.\)\(.\)\(.\)\?') : []
    let l:chars = empty(l:m) ? ['', ' ', ''] : [l:m[1], l:m[2], l:m[3]]
    return l:chars
endfunc

func! s:TabCells(width, chars)
    let [l:first, l:fill, l:last] = a:chars
    if empty(l:first)
        return repeat([' '], a:width)
    endif
    if a:width == 1
        return [l:first]
    endif
    return [l:first] + repeat([l:fill], a:width - 2) + [empty(l:last) ? l:fill : l:last]
endfunc

" Cells and syntax group for a tab of <width> columns.
func! s:TabFill(ch, width, group, tabchars, tabgroup)
    return [s:TabCells(a:width, a:tabchars), empty(a:tabchars[0]) ? a:group : a:tabgroup]
endfunc

func! dsv#tsv#RefreshHeader()
    let l:tabchars = s:TabChars()
    let l:tabgroup = hlexists('Whitespace') ? 'Whitespace' : 'SpecialKey'
    let l:Fill = {ch, width, group -> s:TabFill(ch, width, group, l:tabchars, l:tabgroup)}
    call dsv#header#Refresh('\t', l:Fill)
endfunc
