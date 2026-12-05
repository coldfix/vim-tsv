" Option defaults
let s:defaults = {
\   'delim': '\t',
\   'tabstop_pad': 3,
\   'tabstop_align': 2,
\ }

" Option value: b:tsv_<name>, else g:tsv_<name>, else the default.
function! tsv#get_opt(name)
    let l:name = 'tsv_' . a:name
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

func! s:ComputeTabStops(lines)
    let l:opts = [tsv#get_opt('delim'), tsv#get_opt('tabstop_pad'), tsv#get_opt('tabstop_align')]
    let l:counts = []
    for l:line in a:lines
        call s:MergeMax(l:counts, s:LineWidths(l:line, l:opts))
    endfor
    return l:counts
endfunction

" First and last line visible in the current window. line('w$') is not valid
" before the first redraw (and can be below line('w0') while scrolling), so
" the window height is used instead.
func! s:VisibleRange()
    let l:first = line('w0')
    return [l:first, min([l:first + winheight(0) - 1, line('$')])]
endfunc

" Header lines plus the visible lines.
func! s:VisibleLines(range)
    let [l:first, l:last] = a:range
    let l:header = min([get(b:, 'tsv_header_num', 0), l:first - 1])
    return getline(1, l:header) + getline(l:first, l:last)
endfunc

" Everything the stops (and padding) depend on. Includes the window because
" text properties and 'vartabstop' belong to the view of the last refresh.
func! s:StopsKey(range)
    return [win_getid(), b:changedtick, a:range, get(b:, 'tsv_header_num', 0),
                \ tsv#get_opt('delim'), tsv#get_opt('tabstop_pad'), tsv#get_opt('tabstop_align')]
endfunc

" Whether the stops were already computed for <key>.
func! s:StopsCurrent(key)
    return get(b:, 'tsv_stops_key', []) ==# a:key
endfunc

func! tsv#SetTabs()
    let l:range = s:VisibleRange()
    if s:StopsCurrent(s:StopsKey(l:range))
        return
    endif
    let l:counts = s:ComputeTabStops(s:VisibleLines(l:range))
    let b:tsv_stops = l:counts
    let l:value = join(l:counts, ",")
    if &l:vartabstop !=# l:value
        let &l:vartabstop = l:value
    endif
    let b:tsv_stops_key = s:StopsKey(l:range)
endfunc

func! tsv#HeaderClose(winid=win_getid())
    call setwinvar(a:winid, 'tsv_header_key', [])
    let l:popup = getwinvar(a:winid, 'tsv_popup', 0)
    if l:popup
        call popup_close(l:popup)
    endif
    call setwinvar(a:winid, 'tsv_popup', 0)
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

" Prop types known to exist; reset on every RefreshHeader.
let s:proptypes = {}

func! s:PropType(group)
    let l:name = 'tsv_hl_' . a:group
    if !has_key(s:proptypes, l:name)
        if empty(prop_type_get(l:name))
            call prop_type_add(l:name, {'highlight': a:group})
        endif
        let s:proptypes[l:name] = 1
    endif
    return l:name
endfunc

" Cells and syntax group for a tab of <width> columns.
func! s:TabFill(ch, width, group, tabchars, tabgroup)
    return [s:TabCells(a:width, a:tabchars), empty(a:tabchars[0]) ? a:group : a:tabgroup]
endfunc

" Cells and syntax group for a delimiter padded to <width> columns.
func! s:CsvFill(ch, width, group, tabchars, tabgroup)
    return [[a:ch] + repeat([' '], a:width - 1), a:group]
endfunc

" Split line <lnum> into display cells {'text', 'group', 'end'}: tabs are
" expanded according to <stops> (drawing a separator in the last cell of each
" column) and 'group' is the syntax group to highlight the cell with. 'end'
" marks the last cell of each source character. The syntax group is looked up once per field (at its first
" character) and for each delimiter. Stops after the first
" character that reaches display column <maxcol>.
func! s:ExpandLine(lnum, stops, maxcol, tabchars, tabgroup)
    let l:cells = []
    let l:col = 0
    let l:idx = 0
    let l:stop = 0
    let l:byte = 0
    let l:csv = &filetype ==# 'csv'
    let l:sep = l:csv ? tsv#get_opt('delim') : '\t'
    let l:Fill = function(l:csv ? 's:CsvFill' : 's:TabFill')
    let l:group = ''
    let l:fresh = v:true
    for l:ch in split(getline(a:lnum), '\zs')
        let l:isdelim = l:ch =~# l:sep
        if l:fresh || l:isdelim
            let l:group = synIDattr(synID(a:lnum, l:byte + 1, 1), 'name')
        endif
        let l:fresh = l:isdelim
        let l:byte += strlen(l:ch)
        if l:isdelim
            while l:stop <= l:col
                let l:stop += a:stops[min([l:idx, len(a:stops) - 1])]
                let l:idx += 1
            endwhile
            let [l:texts, l:group] = l:Fill(l:ch, l:stop - l:col, l:group, a:tabchars, a:tabgroup)
        else
            let l:texts = [l:ch]
        endif
        for l:text in l:texts
            call add(l:cells, {'text': l:text, 'group': l:group, 'end': v:false})
            let l:col += strdisplaywidth(l:text)
        endfor
        let l:cells[-1].end = v:true
        if l:col >= a:maxcol
            break
        endif
    endfor
    return l:cells
endfunc

" Drop the cells left of display column <leftcol> and everything after the
" character reaching <leftcol> + <width>. Popup windows reset their own
" horizontal scroll, so this has to be done by hand.
func! s:CropCells(cells, leftcol, width)
    let l:out = []
    let l:col = 0
    for l:cell in a:cells
        let l:col += strdisplaywidth(l:cell.text)
        if l:col > a:leftcol
            call add(l:out, l:cell)
        endif
        if l:cell.end && l:col >= a:leftcol + a:width
            break
        endif
    endfor
    return l:out
endfunc

" Convert cells to a popup line {'text', 'props'}, padded to <width>. Syntax
" groups become text properties, merged where adjacent cells share one.
func! s:CellsToPopupLine(cells, width)
    let l:out = ''
    let l:props = []
    for l:cell in a:cells
        if !empty(l:cell.group)
            let l:start = strlen(l:out) + 1
            let l:len = strlen(l:cell.text)
            let l:type = s:PropType(l:cell.group)
            if !empty(l:props) && l:props[-1].type ==# l:type
                        \ && l:props[-1].col + l:props[-1].length == l:start
                let l:props[-1].length += l:len
            else
                call add(l:props, {'col': l:start, 'length': l:len, 'type': l:type})
            endif
        endif
        let l:out .= l:cell.text
    endfor
    let l:out .= repeat(' ', max([0, a:width - strdisplaywidth(l:out)]))
    return {'text': l:out, 'props': l:props}
endfunc

" Text of header line <lnum> as shown in the popup, scrolled by <leftcol>.
func! s:HeaderText(lnum, stops, leftcol, width, tabchars, tabgroup)
    let l:cells = s:ExpandLine(a:lnum, a:stops, a:leftcol + a:width, a:tabchars, a:tabgroup)
    let l:cells = s:CropCells(l:cells, a:leftcol, a:width)
    return s:CellsToPopupLine(l:cells, a:width)
endfunc

" ' <mode><what>=<val>' for a highlight argument, or '' if there is no color.
func! s:ColorAttr(mode, what, val)
    if empty(a:val) || a:val =~# '^-'
        return ''
    endif
    return ' ' . a:mode . a:what . '=' . a:val
endfunc

func! tsv#DefineHighlight()
    let l:attrs = ' term=underline cterm=underline gui=underline'
    let l:normal = hlID('Normal')
    for l:what in ['fg', 'bg']
        let l:attrs .= s:ColorAttr('cterm', l:what, synIDattr(l:normal, l:what, 'cterm'))
        let l:attrs .= s:ColorAttr('gui', l:what, synIDattr(l:normal, l:what . '#', 'gui'))
    endfor
    execute 'highlight default TsvHeader' . l:attrs
endfunc

" Whether the header of <num> lines is hidden: the text it would cover is
" already visible at the top of the window, or there is no such text.
func! s:HeaderHidden(num)
    return line('w0') <= a:num || line('$') < a:num
endfunc

func! s:PopupOptions(info, num)
    let l:width = a:info.width - a:info.textoff
    return {
        \ 'line': a:info.winrow,
        \ 'col': a:info.wincol + a:info.textoff,
        \ 'minwidth': l:width,
        \ 'maxwidth': l:width,
        \ 'minheight': a:num,
        \ 'maxheight': a:num,
        \ 'pos': 'topleft',
        \ 'wrap': v:false,
        \ 'scrollbar': v:false,
        \ 'highlight': 'TsvHeader',
        \ 'zindex': 50,
        \ }
endfunc

" Show/refresh the header popup for the current window.
func! tsv#RefreshHeader()
    if index(['tsv', 'csv'], &filetype) < 0 || !exists('b:tsv_header_num')
        call tsv#HeaderClose()
        return
    endif
    let l:num = b:tsv_header_num
    if s:HeaderHidden(l:num)
        call tsv#HeaderClose()
        return
    endif
    let l:opts = s:PopupOptions(getwininfo(win_getid())[0], l:num)
    let l:popup = get(w:, 'tsv_popup', 0)
    if l:popup && empty(popup_getpos(l:popup))
        let l:popup = 0
    endif
    let l:leftcol = winsaveview().leftcol
    let l:stops = get(b:, 'tsv_stops', [])
    if empty(l:stops)
        let l:stops = [&l:tabstop]
    endif
    let l:key = [b:changedtick, l:num, l:opts, l:leftcol, l:stops, &l:list, &l:listchars,
                \ &l:tabstop, tsv#get_opt('delim'), l:popup]
    if get(w:, 'tsv_header_key', []) ==# l:key
        return
    endif
    let s:proptypes = {}
    let l:tabchars = s:TabChars()
    let l:tabgroup = hlexists('Whitespace') ? 'Whitespace' : 'SpecialKey'
    let l:text = map(range(1, l:num), {_, v -> s:HeaderText(v, l:stops, l:leftcol,
                \ l:opts.minwidth, l:tabchars, l:tabgroup)})
    if l:popup
        call popup_move(l:popup, l:opts)
        call popup_settext(l:popup, l:text)
    else
        let w:tsv_popup = popup_create(l:text, l:opts)
        let l:key[-1] = w:tsv_popup
    endif
    let w:tsv_header_key = l:key
endfunc

func! tsv#Header(num=1)
    let b:tsv_header_num = a:num
    call tsv#RefreshHeader()
endfunc

" CSV: columns are aligned with virtual text instead of tab stops, so the
" file itself is never modified.

" ',' or ';', whichever is more frequent in the first lines.
func! tsv#DetectDelim()
    let l:text = join(getline(1, 100), "\n")
    let l:commas = count(l:text, ',')
    return count(l:text, ';') > l:commas ? ';' : ','
endfunc

func! s:PadType()
    if empty(prop_type_get('tsv_pad'))
        call prop_type_add('tsv_pad', {})
    endif
endfunc

" Add the padding that follows each delimiter of line <lnum>.
" One prop per cell: wider virtual text is drawn wrongly when scrolled.
" (prop_add_list() cannot add virtual text, so this is one prop_add per cell.)
func! s:PadLine(lnum, stops, delim)
    let l:line = getline(a:lnum)
    let l:prop = {'type': 'tsv_pad', 'text': ' '}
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
    let [l:range, l:state] = get(b:, 'tsv_pad_last', [[1, line('$')], [-1]])
    if l:state[0] != b:changedtick
        let l:range = [1, line('$')]
    endif
    call prop_remove({'type': 'tsv_pad', 'all': v:true}, l:range[0], min([l:range[1], line('$')]))
endfunc

" What the existing padding depends on besides the lines' text.
func! s:PadState(stops)
    return [b:changedtick, a:stops, tsv#get_opt('delim'), tsv#get_opt('tabstop_pad'), tsv#get_opt('tabstop_align')]
endfunc

" The previously padded range if it can be reused for <stops> and overlaps
" <range>, else [].
func! s:PadReusable(range, stops)
    let [l:old, l:state] = get(b:, 'tsv_pad_last', [[], []])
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
    let l:type = {'type': 'tsv_pad', 'all': v:true}
    if a:old[0] < a:range[0]
        call prop_remove(l:type, a:old[0], a:range[0] - 1)
    endif
    if a:old[1] > a:range[1]
        call prop_remove(l:type, a:range[1] + 1, a:old[1])
    endif
    let l:delim = tsv#get_opt('delim')
    for l:lnum in s:Span(a:range[0], min([a:range[1], a:old[0] - 1])) + s:Span(max([a:range[0], a:old[1] + 1]), a:range[1])
        call s:PadLine(l:lnum, a:stops, l:delim)
    endfor
endfunc

" Re-align the visible lines.
func! tsv#PadRefresh()
    let l:key = s:StopsKey(s:VisibleRange())
    if s:StopsCurrent(l:key)
        return
    endif
    call s:PadType()
    let l:range = s:VisibleRange()
    let l:stops = s:ComputeTabStops(s:VisibleLines(l:range))
    let l:old = s:PadReusable(l:range, l:stops)
    if !empty(l:old)
        call s:PadShift(l:old, l:range, l:stops)
    else
        call s:PadClear()
        " line('w0') can still change after the props were removed (e.g. with
        " 'scrolloff'), so only query it once, afterwards.
        let l:range = s:VisibleRange()
        let l:stops = s:ComputeTabStops(s:VisibleLines(l:range))
        call s:PadAll(l:range, l:stops)
    endif
    let b:tsv_stops = l:stops
    let b:tsv_pad_last = [l:range, s:PadState(l:stops)]
    let b:tsv_stops_key = s:StopsKey(l:range)
endfunc

func! s:PadAll(range, stops)
    let l:delim = tsv#get_opt('delim')
    for l:lnum in range(a:range[0], a:range[1])
        call s:PadLine(l:lnum, a:stops, l:delim)
    endfor
endfunc
