func! dsv#header#Close(winid=win_getid())
    call setwinvar(a:winid, 'dsv_header_key', [])
    let l:popup = getwinvar(a:winid, 'dsv_popup', 0)
    if l:popup
        call popup_close(l:popup)
    endif
    call setwinvar(a:winid, 'dsv_popup', 0)
endfunc

" Prop types known to exist; reset on every RefreshHeader.
let s:proptypes = {}

func! s:PropType(group)
    let l:name = 'dsv_hl_' . a:group
    if !has_key(s:proptypes, l:name)
        if empty(prop_type_get(l:name))
            call prop_type_add(l:name, {'highlight': a:group})
        endif
        let s:proptypes[l:name] = 1
    endif
    return l:name
endfunc

" Split line <lnum> into display cells {'text', 'group', 'end'}: delimiters
" are expanded according to <stops> and 'group' is the syntax group to highlight the cell with. 'end'
" marks the last cell of each source character. The syntax group is looked up
" once per field (at its first character) and for each delimiter. Delimiters
" matching <sep> are replaced by the cells <Fill>(char, width, group) returns
" as [cells, group]. Stops after the first character that reaches display column <maxcol>.
func! s:ExpandLine(lnum, stops, maxcol, sep, Fill)
    let l:cells = []
    let l:col = 0
    let l:idx = 0
    let l:stop = 0
    let l:byte = 0
    let l:group = ''
    let l:fresh = v:true
    for l:ch in split(getline(a:lnum), '\zs')
        let l:isdelim = l:ch =~# a:sep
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
            let [l:texts, l:group] = a:Fill(l:ch, l:stop - l:col, l:group)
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
func! s:HeaderText(lnum, stops, leftcol, width, sep, Fill)
    let l:cells = s:ExpandLine(a:lnum, a:stops, a:leftcol + a:width, a:sep, a:Fill)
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

func! dsv#header#DefineHighlight()
    let l:attrs = ' term=underline cterm=underline gui=underline'
    let l:normal = hlID('Normal')
    for l:what in ['fg', 'bg']
        let l:attrs .= s:ColorAttr('cterm', l:what, synIDattr(l:normal, l:what, 'cterm'))
        let l:attrs .= s:ColorAttr('gui', l:what, synIDattr(l:normal, l:what . '#', 'gui'))
    endfor
    execute 'highlight default DsvHeader' . l:attrs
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
        \ 'highlight': 'DsvHeader',
        \ 'zindex': 50,
        \ }
endfunc

" Show/refresh the header popup for the current window. <sep> matches the
" delimiter; <Fill> draws the delimiters (see s:ExpandLine).
func! dsv#header#Refresh(sep, Fill)
    if dsv#common#get_opt('header_lines') <= 0
        call dsv#header#Close()
        return
    endif
    let l:num = dsv#common#get_opt('header_lines')
    if s:HeaderHidden(l:num)
        call dsv#header#Close()
        return
    endif
    let l:opts = s:PopupOptions(getwininfo(win_getid())[0], l:num)
    let l:popup = get(w:, 'dsv_popup', 0)
    if l:popup && empty(popup_getpos(l:popup))
        let l:popup = 0
    endif
    let l:leftcol = winsaveview().leftcol
    let l:stops = get(b:, 'dsv_stops', [])
    if empty(l:stops)
        let l:stops = [&l:tabstop]
    endif
    let l:key = [b:changedtick, l:num, l:opts, l:leftcol, l:stops, &l:list, &l:listchars,
                \ &l:tabstop, a:sep, l:popup]
    if get(w:, 'dsv_header_key', []) ==# l:key
        return
    endif
    let s:proptypes = {}
    let l:text = map(range(1, l:num), {_, v -> s:HeaderText(v, l:stops, l:leftcol,
                \ l:opts.minwidth, a:sep, a:Fill)})
    if l:popup
        call popup_move(l:popup, l:opts)
        call popup_settext(l:popup, l:text)
    else
        let w:dsv_popup = popup_create(l:text, l:opts)
        let l:key[-1] = w:dsv_popup
    endif
    let w:dsv_header_key = l:key
endfunc

" Set the number of header lines for the current buffer and redraw.
func! dsv#header#SetLines(num)
    let b:dsv_header_lines = a:num
    call call('dsv#' . &filetype . '#RefreshHeader', [])
endfunc
