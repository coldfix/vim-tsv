" Set defaults

function s:set_var(name, value)
    if !exists(a:name)
        let {a:name} = a:value
    endif
endfunction

call s:set_var('g:tsv_delim', '\t')
call s:set_var('g:tsv_header_lines', 1)
call s:set_var('g:tsv_tabstop_min', 4)
call s:set_var('g:tsv_tabstop_pad', 3)
call s:set_var('g:tsv_tabstop_align', 2)

" TODO:
" - [ ] delete column(s): d[n]c
" - [ ] cycle rows <Enter>/<S-Enter>
" - [ ] show header -> csv.vim
" - [ ] add variables to selectively enable autocommands
" - [ ] auto determine initial Delim
" - [ ] vertical index

function! tsv#get_var(name, default)
    return get(b:, a:name, get(g:, a:name, a:default))
endfunction

    func! tsv#SetTabs()
        if win_gettype() ==# 'popup' || (has('nvim') && nvim_win_get_config(0).relative !=# '')
            return
        endif
        let l:hdrn = get(b:, 'tsv_header_lines', g:tsv_header_lines)
        let l:sig = join([g:tsv_delim, g:tsv_tabstop_pad, g:tsv_tabstop_align, g:tsv_tabstop_min], "|")
        let l:w0 = line('w0')
        let l:key = [l:w0, line('w$'), b:changedtick, l:hdrn, l:sig]
        if get(w:, 'tsv_tabs_key', []) ==# l:key
            if &l:vartabstop !=# w:tsv_tabs_val
                let &l:vartabstop = w:tsv_tabs_val
            endif
            return
        endif
        let l:counts = []
        let l:lines = filter(getline(l:w0, l:key[1]), 'v:val !=# ""')
        if empty(l:lines) && exists('w:tsv_tabs_val')
            let w:tsv_tabs_key = l:key
            if &l:vartabstop !=# w:tsv_tabs_val
                let &l:vartabstop = w:tsv_tabs_val
            endif
            return
        endif
        if l:w0 > 1 && l:hdrn > 0
            let l:lines = getline(1, l:hdrn) + l:lines
        endif
        if !exists('b:tsv_cache') || b:tsv_cache_sig !=# l:sig || len(b:tsv_cache) > 20000
            let b:tsv_cache = {}
            let b:tsv_cache_sig = l:sig
        endif
        let l:align = max([g:tsv_tabstop_align, 1])
        for l:line in l:lines
            if !has_key(b:tsv_cache, l:line)
                let l:w = []
                for l:item in split(l:line, g:tsv_delim, 1)
                    let l:len = strdisplaywidth(l:item) + g:tsv_tabstop_pad
                    let l:len = ((l:len + l:align - 1) / l:align) * l:align
                    call add(l:w, max([l:len, g:tsv_tabstop_min]))
                endfor
                let b:tsv_cache[l:line] = l:w
            endif
            let l:widths = b:tsv_cache[l:line]
            let l:n = len(l:widths)
            if l:n > len(l:counts)
                call extend(l:counts, repeat([0], l:n - len(l:counts)))
            endif
            for l:i in range(l:n)
                if l:counts[l:i] < l:widths[l:i]
                    let l:counts[l:i] = l:widths[l:i]
                endif
            endfor
        endfor
        let l:new = join(l:counts, ",")
        let w:tsv_tabs_key = l:key
        let w:tsv_tabs_val = l:new
        if l:new !=# &l:vartabstop
            let &l:vartabstop = l:new
        endif
    endfunc

func! s:has_header()
    return exists('w:tsv_header') && w:tsv_header != 0
endfunc

" Colors for the header: a slightly lighter/darker copy of Normal with dimmed
" text. Override with your own `highlight TsvHeader ...`.
func! s:rgb(name, what)
    let l:c = synIDattr(synIDtrans(hlID(a:name)), a:what . '#')
    if l:c !~# '^#\x\{6}$'
        return []
    endif
    return [str2nr(l:c[1:2], 16), str2nr(l:c[3:4], 16), str2nr(l:c[5:6], 16)]
endfunc

func! s:mix(a, b, t)
    return printf('#%02x%02x%02x',
        \ float2nr(a:a[0] * (1 - a:t) + a:b[0] * a:t),
        \ float2nr(a:a[1] * (1 - a:t) + a:b[1] * a:t),
        \ float2nr(a:a[2] * (1 - a:t) + a:b[2] * a:t))
endfunc

func! tsv#Highlight()
    let l:fg = s:rgb('Normal', 'fg')
    let l:bg = s:rgb('Normal', 'bg')
    if empty(l:fg) || empty(l:bg)
        highlight default link TsvHeader CursorLine
    else
        execute 'highlight default TsvHeader guifg=' . s:mix(l:fg, l:bg, 0.3)
            \ . ' guibg=' . s:mix(l:bg, l:fg, 0.06)
    endif
endfunc

" The header is a popup (Vim) or floating window (Neovim) overlaying the top
" rows of the window. It can not be focused and goes away with its window.
func! tsv#CloseHeader(winid=win_getid())
    let l:h = getwinvar(a:winid, 'tsv_header', 0)
    if l:h
        if has('nvim')
            if nvim_win_is_valid(l:h)
                call nvim_win_close(l:h, v:true)
            endif
        else
            call popup_close(l:h)
        endif
        call setwinvar(a:winid, 'tsv_header', 0)
    endif
endfunc

func! s:header_alive(h)
    return has('nvim') ? nvim_win_is_valid(a:h) : !empty(popup_getpos(a:h))
endfunc

" Vim resets the horizontal scroll of a popup on redraw, so the visible part
" of the header is rendered to text here instead of scrolling the popup.
func! s:header_text(num, leftcol)
    let l:ts = map(split(&l:vartabstop, ','), 'str2nr(v:val)') + [&l:tabstop]
    let l:nw = &l:number ? max([&l:numberwidth, len(line('$')) + 1]) : 0
    let l:tc = split(matchstr(&listchars, 'tab:\zs[^,]*'), '\zs')
    let l:res = []
    for l:line in getline(1, a:num)
        let l:out = ''
        let l:stop = 0
        let l:fields = split(l:line, "\t", 1)
        for l:i in range(len(l:fields))
            let l:out .= l:fields[l:i]
            let l:stop += get(l:ts, l:i, l:ts[-1])
            let l:n = max([l:stop - strdisplaywidth(l:out), 1])
            if l:i == len(l:fields) - 1 || !&l:list || len(l:tc) < 2
                let l:out .= repeat(' ', l:n)
            else
                let l:out .= l:tc[0] . repeat(l:tc[1], l:n - 1)
                if len(l:tc) > 2
                    let l:out = strcharpart(l:out, 0, strchars(l:out) - 1) . l:tc[2]
                endif
            endif
        endfor
        call add(l:res, repeat(' ', l:nw) . strcharpart(l:out, a:leftcol))
    endfor
    return l:res
endfunc

func! tsv#Header()
    if !tsv#IsTsv() || (!has('nvim') && win_gettype() ==# 'popup')
        return
    endif
    if has('nvim') && nvim_win_get_config(0).relative !=# ''
        return
    endif
    let l:num = get(b:, 'tsv_header_lines', g:tsv_header_lines)
    if l:num <= 0 || line('w0') <= l:num
        call tsv#CloseHeader()
        return
    endif
    let l:width = winwidth(0)
    let l:h = get(w:, 'tsv_header', 0)
    let l:alive = l:h && s:header_alive(l:h)
    let l:geom = [win_screenpos(0), l:width, l:num, bufnr('%')]
    let l:view = [winsaveview().leftcol, &l:list, &l:number, &l:numberwidth, &l:vartabstop, b:changedtick]
    if l:alive && get(w:, 'tsv_hgeom', []) ==# l:geom && get(w:, 'tsv_hview', []) ==# l:view
        return
    endif
    if !l:alive || get(w:, 'tsv_hgeom', []) !=# l:geom
        if has('nvim')
            let l:cfg = {'relative': 'win', 'win': win_getid(), 'row': 0, 'col': 0,
                \ 'width': l:width, 'height': l:num}
            if l:alive
                call nvim_win_set_config(l:h, l:cfg)
            else
                let l:cfg.focusable = v:false
                let l:cfg.style = 'minimal'
                let l:cfg.zindex = 50
                let l:h = nvim_open_win(bufnr('%'), v:false, l:cfg)
                call setwinvar(l:h, '&winhighlight', 'Normal:TsvHeader,NormalFloat:TsvHeader')
                call setwinvar(l:h, '&wrap', 0)
                let w:tsv_header = l:h
            endif
        else
            let [l:row, l:col] = l:geom[0]
            let l:opts = {
                \ 'line': l:row, 'col': l:col, 'pos': 'topleft',
                \ 'minwidth': l:width, 'maxwidth': l:width,
                \ 'minheight': l:num, 'maxheight': l:num,
                \ 'firstline': 1, 'wrap': 0, 'scrollbar': 0, 'zindex': 50,
                \ 'highlight': 'TsvHeader',
                \ }
            if l:alive
                call popup_setoptions(l:h, l:opts)
            else
                let l:h = popup_create(s:header_text(l:num, l:view[0]), l:opts)
                let w:tsv_header = l:h
            endif
        endif
        let w:tsv_hgeom = l:geom
        let w:tsv_hview = []
    endif
    if get(w:, 'tsv_hview', []) !=# l:view
        if has('nvim')
            call setwinvar(l:h, '&list', l:view[1])
            call setwinvar(l:h, '&number', l:view[2])
            call setwinvar(l:h, '&numberwidth', l:view[3])
            call win_execute(l:h, 'call winrestview({"topline": 1, "lnum": 1, "leftcol": ' . l:view[0] . '})')
        else
            call popup_settext(l:h, s:header_text(l:num, l:view[0]))
        endif
        let w:tsv_hview = l:view
    endif
endfunc

func! tsv#Refresh()
    call tsv#SetTabs()
    call tsv#Header()
endfunc

func! s:close_later(winid, ...)
    call tsv#CloseHeader(a:winid)
endfunc

func! tsv#OnWinClosed(id)
    if getwinvar(a:id, 'tsv_header', 0)
        call timer_start(0, function('s:close_later', [a:id]))
    endif
endfunc

func! tsv#CheckHeader()
    if s:has_header() && !tsv#IsTsv()
        call tsv#CloseHeader()
    endif
endfunc

func! tsv#IsTsv()
    return &filetype ==# 'tsv' || &filetype ==# 'csv'
endfunc

" CSV files are shown with tabs as delimiters so that 'vartabstop' can align
" them, and are converted back when writing. Delimiters inside double quotes
" (also across lines) are left alone, so the conversion is lossless.
func! tsv#Convert(lines, from, to)
    let l:pat = '\V' . escape(a:from, '\')
    let l:quoted = 0
    let l:res = []
    for l:line in a:lines
        if !l:quoted && stridx(l:line, '"') < 0
            call add(l:res, join(split(l:line, l:pat, 1), a:to))
            continue
        endif
        let l:out = ''
        let l:pos = 0
        while 1
            let l:q = stridx(l:line, '"', l:pos)
            if l:q < 0
                let l:rest = strpart(l:line, l:pos)
                let l:out .= l:quoted ? l:rest : join(split(l:rest, l:pat, 1), a:to)
                break
            endif
            let l:seg = strpart(l:line, l:pos, l:q - l:pos)
            let l:out .= (l:quoted ? l:seg : join(split(l:seg, l:pat, 1), a:to)) . '"'
            let l:quoted = !l:quoted
            let l:pos = l:q + 1
        endwhile
        call add(l:res, l:out)
    endfor
    return l:res
endfunc

" Delimiter: b:tsv_csv_delim, else g:tsv_csv_delim, else detected from the
" first lines of the file (',' ';' or '|'), else ','.
func! tsv#CsvDelim()
    return get(b:, 'tsv_csv_delim', get(g:, 'tsv_csv_delim', ','))
endfunc

func! s:detect_delim(file)
    let l:best = ','
    let l:max = 0
    let l:sample = map(readfile(a:file, '', 20), 'substitute(v:val, ''"[^"]*"'', "", "g")')
    for l:d in [',', ';', '|']
        let l:count = 0
        let l:pat = '\V' . l:d
        for l:line in l:sample
            let l:count += len(split(l:line, l:pat, 1)) - 1
        endfor
        if l:count > l:max
            let [l:best, l:max] = [l:d, l:count]
        endif
    endfor
    return l:best
endfunc

func! tsv#CsvRead(file, whole)
    if !filereadable(a:file)
        if a:whole
            setlocal filetype=csv
        endif
        return
    endif
    if a:whole && !exists('b:tsv_csv_delim') && !exists('g:tsv_csv_delim')
        let b:tsv_csv_delim = s:detect_delim(a:file)
    endif
    if a:whole
        silent execute 'keepalt 0read ' . fnameescape(a:file)
        let l:readlast = line("']")
        if line('$') > l:readlast
            silent execute l:readlast + 1 . ',$delete _'
        endif
        let l:first = 1
        let l:last = line('$')
    else
        silent execute 'keepalt read ' . fnameescape(a:file)
        let l:first = line("'[")
        let l:last = line("']")
    endif
    call setline(l:first, tsv#Convert(getline(l:first, l:last), tsv#CsvDelim(), "\t"))
    if a:whole
        setlocal nomodified
        setlocal filetype=csv
    endif
endfunc

func! tsv#CsvWrite(file, whole)
    let l:first = a:whole ? 1 : line("'[")
    let l:last = a:whole ? line('$') : line("']")
    let l:lines = tsv#Convert(getline(l:first, l:last), "\t", tsv#CsvDelim())
    if &fileformat ==# 'dos'
        call map(l:lines, 'v:val . "\r"')
    endif
    let l:enc = empty(&fileencoding) ? &encoding : &fileencoding
    if l:enc !=# &encoding
        call map(l:lines, 'iconv(v:val, &encoding, l:enc)')
    endif
    if &bomb && l:first == 1
        let l:lines[0] = (l:enc =~? '^utf-8$' ? "\xef\xbb\xbf" : '') . l:lines[0]
    endif
    let l:flags = (&endofline || &fixendofline) ? '' : 'b'
    if writefile(l:lines, a:file, l:flags) != 0
        echoerr 'Cannot write ' . a:file
        return
    endif
    if a:whole && fnamemodify(a:file, ':p') ==# expand('%:p')
        setlocal nomodified
    endif
    echo '"' . a:file . '" ' . len(l:lines) . 'L written (csv)'
endfunc

call tsv#Highlight()

" Column editing. Rows are split on tabs; in csv buffers tabs inside double
" quotes (also across lines) are part of a field. Lines that start inside a
" quoted field are continuations and are never touched.
func! s:split(line, quoted, csv)
    if !a:csv || (!a:quoted && stridx(a:line, '"') < 0)
        return [split(a:line, '\t', 1), a:quoted]
    endif
    let l:fields = []
    let l:cur = ''
    let l:quoted = a:quoted
    let l:pos = 0
    while 1
        let l:q = stridx(a:line, '"', l:pos)
        let l:seg = l:q < 0 ? strpart(a:line, l:pos) : strpart(a:line, l:pos, l:q - l:pos)
        if l:quoted
            let l:cur .= l:seg
        else
            let l:parts = split(l:seg, '\t', 1)
            let l:cur .= l:parts[0]
            for l:p in l:parts[1:]
                call add(l:fields, l:cur)
                let l:cur = l:p
            endfor
        endif
        if l:q < 0
            break
        endif
        let l:cur .= '"'
        let l:quoted = !l:quoted
        let l:pos = l:q + 1
    endwhile
    call add(l:fields, l:cur)
    return [l:fields, l:quoted]
endfunc

" Whether line LNUM starts inside a quoted field. The scan resumes from the
" last computed line while the buffer is unchanged.
func! s:quoted_at(lnum)
    let l:c = get(b:, 'tsv_qcache', {})
    if get(l:c, 'tick', -1) != b:changedtick || l:c.lnum > a:lnum
        let l:c = {'tick': b:changedtick, 'lnum': 1, 'quoted': 0}
    endif
    let l:quoted = l:c.quoted
    if l:c.lnum < a:lnum
        for l:line in getline(l:c.lnum, a:lnum - 1)
            let l:quoted = s:split(l:line, l:quoted, 1)[1]
        endfor
        let l:c.lnum = a:lnum
        let l:c.quoted = l:quoted
    endif
    let b:tsv_qcache = l:c
    return l:quoted
endfunc

" 0-based column of the cursor.
func! tsv#CurrentColumn()
    let l:csv = &filetype ==# 'csv'
    let l:quoted = l:csv ? s:quoted_at(line('.')) : 0
    let l:prefix = strpart(getline('.'), 0, col('.') - 1)
    if !l:csv
        return len(substitute(l:prefix, '[^\t]', '', 'g'))
    endif
    return len(s:split(l:prefix, l:quoted, l:csv)[0]) - 1
endfunc

func! s:edit_columns(first, last, idx, Fn)
    let l:csv = &filetype ==# 'csv'
    let l:cur = line('.')
    let l:curfields = []
    let l:quoted = 0
    let l:base = l:csv ? 1 : a:first
    let l:lines = getline(l:base, a:last)
    let l:runstart = 0
    let l:run = []
    let l:i = 0
    for l:line in l:lines
        let l:lnum = l:base + l:i
        let l:i += 1
        let l:start = l:quoted
        let [l:fields, l:quoted] = s:split(l:line, l:quoted, l:csv)
        if l:start || l:lnum < a:first
            if !empty(l:run)
                call setline(l:runstart, l:run)
                let l:run = []
            endif
            continue
        endif
        let l:fields = a:Fn(l:fields, a:idx)
        let l:new = join(l:fields, "\t")
        if l:new !=# l:line
            if empty(l:run)
                let l:runstart = l:lnum
            endif
            call add(l:run, l:new)
        elseif !empty(l:run)
            call setline(l:runstart, l:run)
            let l:run = []
        endif
        if l:lnum == l:cur
            let l:curfields = l:fields
        endif
    endfor
    if !empty(l:run)
        call setline(l:runstart, l:run)
    endif
    if !empty(l:curfields)
        let l:off = 0
        for l:f in l:curfields[: a:idx - 1]
            let l:off += len(l:f) + 1
        endfor
        call cursor(l:cur, l:off + 1)
    endif
endfunc

func! s:insert(fields, idx)
    let l:f = a:fields
    while len(l:f) < a:idx
        call add(l:f, '')
    endwhile
    return (a:idx > 0 ? l:f[: a:idx - 1] : []) + repeat([''], s:count) + l:f[a:idx :]
endfunc

func! s:delete(fields, idx)
    return (a:idx > 0 ? a:fields[: a:idx - 1] : []) + a:fields[a:idx + s:count :]
endfunc

" Insert COUNT empty columns before (or after, if AFTER) the cursor column.
func! tsv#InsertColumn(after, count, ...)
    let s:count = max([a:count, 1])
    let l:first = a:0 ? a:1 : 1
    let l:last = a:0 > 1 ? a:2 : line('$')
    call s:edit_columns(l:first, l:last, tsv#CurrentColumn() + (a:after ? 1 : 0), function('s:insert'))
endfunc

" Delete COUNT columns starting at the cursor column.
func! tsv#DeleteColumn(count, ...)
    let s:count = max([a:count, 1])
    let l:first = a:0 ? a:1 : 1
    let l:last = a:0 > 1 ? a:2 : line('$')
    call s:edit_columns(l:first, l:last, tsv#CurrentColumn(), function('s:delete'))
endfunc

" Move to the start of the next COUNT columns, continuing on the next row.
" Columns are delimited by literal tabs.
func! tsv#NextColumn(count)
    for l:n in range(max([a:count, 1]))
        let l:lnum = line('.')
        let l:idx = stridx(getline(l:lnum), "\t", col('.') - 1)
        if l:idx >= 0
            call cursor(l:lnum, l:idx + 2)
        elseif l:lnum < line('$')
            call cursor(l:lnum + 1, 1)
        endif
    endfor
endfunc

" Move to the start of the current column, or the previous COUNT columns.
func! tsv#PrevColumn(count)
    for l:n in range(max([a:count, 1]))
        let l:lnum = line('.')
        let l:col = col('.')
        if l:col > 1
            let l:idx = l:col >= 3 ? strridx(getline(l:lnum), "\t", l:col - 3) : -1
            call cursor(l:lnum, l:idx + 2)
        elseif l:lnum > 1
            call cursor(l:lnum - 1, strridx(getline(l:lnum - 1), "\t") + 2)
        endif
    endfor
endfunc
