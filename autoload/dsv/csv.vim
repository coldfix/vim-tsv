" CSV: columns are aligned with virtual text instead of tab stops, so the
" file itself is never modified.

" ',' or ';', whichever is more frequent in the first lines.
func! dsv#csv#DetectDelim()
    let l:text = join(getline(1, 100), "\n")
    let l:commas = count(l:text, ',')
    return count(l:text, ';') > l:commas ? ';' : ','
endfunc

func! s:PadType()
    if empty(prop_type_get('dsv_pad'))
        call prop_type_add('dsv_pad', {})
    endif
endfunc

" Add the padding that follows each delimiter of line <lnum>.
" One prop per cell: wider virtual text is drawn wrongly when scrolled.
" (prop_add_list() cannot add virtual text, so this is one prop_add per cell.)
func! s:PadLine(lnum, stops, delim)
    let l:line = getline(a:lnum)
    let l:prop = {'type': 'dsv_pad', 'text': ' '}
    let l:start = 0
    let l:i = 0
    for l:m in matchstrlist([l:line], a:delim)
        let l:end = l:m.byteidx + strlen(l:m.text)
        let l:pad = a:stops[l:i] - strdisplaywidth(strpart(l:line, l:start, l:end - l:start))
        for l:_ in range(l:pad)
            call prop_add(a:lnum, l:end + 1, l:prop)
        endfor
        let l:start = l:end
        let l:i += 1
    endfor
endfunc

" Remove the padding added by the last refresh. Props move with their lines,
" so the remembered range is only valid if the text did not change since.
func! s:PadClear()
    let [l:range, l:state] = get(b:, 'dsv_pad_last', [[1, line('$')], [-1]])
    if l:state[0] != b:changedtick
        let l:range = [1, line('$')]
    endif
    call prop_remove({'type': 'dsv_pad', 'all': v:true}, l:range[0], min([l:range[1], line('$')]))
endfunc

" What the existing padding depends on besides the lines' text.
func! s:PadState(stops)
    return [b:changedtick, a:stops, dsv#common#get_opt('delim'), dsv#common#get_opt('tabstop_pad'), dsv#common#get_opt('tabstop_align')]
endfunc

" The previously padded range if it can be reused for <stops> and overlaps
" <range>, else [].
func! s:PadReusable(range, stops)
    let [l:old, l:state] = get(b:, 'dsv_pad_last', [[], []])
    if empty(l:old) || l:state !=# s:PadState(a:stops) || l:old[1] < a:range[0] || l:old[0] > a:range[1]
        return []
    endif
    return l:old
endfunc

" Line numbers from <first> to <last>, or none if <last> < <first>.
func! s:Span(first, last)
    return a:last < a:first ? [] : range(a:first, a:last)
endfunc

" Move the padding from <old> to <range>, only touching the difference.
func! s:PadShift(old, range, stops)
    let l:type = {'type': 'dsv_pad', 'all': v:true}
    if a:old[0] < a:range[0]
        call prop_remove(l:type, a:old[0], a:range[0] - 1)
    endif
    if a:old[1] > a:range[1]
        call prop_remove(l:type, a:range[1] + 1, a:old[1])
    endif
    let l:delim = dsv#common#get_opt('delim')
    for l:lnum in s:Span(a:range[0], min([a:range[1], a:old[0] - 1])) + s:Span(max([a:range[0], a:old[1] + 1]), a:range[1])
        call s:PadLine(l:lnum, a:stops, l:delim)
    endfor
endfunc

" Re-align the visible lines.
func! dsv#csv#PadRefresh()
    let l:key = dsv#common#StopsKey(dsv#common#VisibleRange())
    if dsv#common#StopsCurrent(l:key)
        return
    endif
    call s:PadType()
    let l:range = dsv#common#VisibleRange()
    let l:stops = dsv#common#ComputeTabStops(dsv#common#VisibleLines(l:range))
    let l:old = s:PadReusable(l:range, l:stops)
    if !empty(l:old)
        call s:PadShift(l:old, l:range, l:stops)
    else
        call s:PadClear()
        " line('w0') can still change after the props were removed (e.g. with
        " 'scrolloff'), so only query it once, afterwards.
        let l:range = dsv#common#VisibleRange()
        let l:stops = dsv#common#ComputeTabStops(dsv#common#VisibleLines(l:range))
        call s:PadAll(l:range, l:stops)
    endif
    let b:dsv_stops = l:stops
    let b:dsv_pad_last = [l:range, s:PadState(l:stops)]
    let b:dsv_stops_key = dsv#common#StopsKey(l:range)
endfunc

func! s:PadAll(range, stops)
    let l:delim = dsv#common#get_opt('delim')
    for l:lnum in range(a:range[0], a:range[1])
        call s:PadLine(l:lnum, a:stops, l:delim)
    endfor
endfunc
" Cells and syntax group for a delimiter padded to <width> columns.
func! s:Fill(ch, width, group)
    return [[a:ch] + repeat([' '], a:width - 1), a:group]
endfunc

func! dsv#csv#RefreshHeader()
    call dsv#header#Refresh(dsv#common#get_opt('delim'), function('s:Fill'))
endfunc
