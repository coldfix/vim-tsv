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
        if exists('w:tsv_owner')
            return
        endif
        let l:counts = []
        let l:lines = getline(line('w0'), line('w$'))
        if s:has_header()
            let l:lines = getline(1, get(b:, 'tsv_header_lines', g:tsv_header_lines)) + l:lines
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

func! s:has_header()
    return exists('w:tsv_header') && win_id2win(w:tsv_header) > 0
endfunc

" The header is a small split above the window. It is bounced out of
" (see tsv#HeaderEnter) and closed together with its owner window.
func! tsv#Header(num=1)
    if s:has_header() && getwinvar(w:tsv_header, 'tsv_owner') == win_getid()
        return
    endif
    let l:owner = win_getid()
    noautocmd exe "above " . a:num . " split"
    let w:tsv_owner = l:owner
    unlet! w:tsv_header
    setl scrollopt=hor scrollbind nowrap winfixheight nocursorline
    let &l:stl = "%#Normal#" . repeat("_", winwidth(0))
    call cursor(1, 1)
    let l:header = win_getid()
    noautocmd call win_gotoid(l:owner)
    let w:tsv_header = l:header
    setl scrollopt=hor scrollbind nowrap
endfunc

func! tsv#HeaderEnter()
    if exists('w:tsv_owner') && win_id2win(w:tsv_owner) > 0
        noautocmd call win_gotoid(w:tsv_owner)
    endif
endfunc

func! s:close_win(id, ...)
    if win_id2win(a:id) == 0
        return
    endif
    if winnr('$') == 1
        quit
    else
        call win_execute(a:id, 'close')
    endif
endfunc

func! tsv#OnWinClosed(id)
    let l:header = getwinvar(a:id, 'tsv_header', 0)
    if l:header && getwinvar(l:header, 'tsv_owner') == a:id
        call timer_start(0, function('s:close_win', [l:header]))
    endif
endfunc

func! tsv#CheckHeader()
    if s:has_header() && !tsv#IsTsv()
        call timer_start(0, function('s:close_win', [w:tsv_header]))
        unlet w:tsv_header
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
    let l:flen = len(a:from)
    let l:quoted = 0
    let l:res = []
    for l:line in a:lines
        if !l:quoted && stridx(l:line, '"') < 0
            call add(l:res, join(split(l:line, l:pat, 1), a:to))
            continue
        endif
        let l:out = ''
        let l:i = 0
        let l:n = len(l:line)
        while l:i < l:n
            let l:c = l:line[l:i]
            if l:c ==# '"'
                let l:quoted = !l:quoted
            elseif !l:quoted && strpart(l:line, l:i, l:flen) ==# a:from
                let l:out .= a:to
                let l:i += l:flen
                continue
            endif
            let l:out .= l:c
            let l:i += 1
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
        for l:line in l:sample
            let l:count += len(split(l:line, '\V' . l:d, 1)) - 1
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
        let l:empty = line2byte(1) == -1
        silent execute 'keepalt 0read ' . fnameescape(a:file)
        if !l:empty
            silent $delete _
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
