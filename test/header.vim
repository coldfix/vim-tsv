" Regression tests for the header popup. Run with test/run.sh
set nocompatible encoding=utf-8
let &runtimepath = fnamemodify(expand('<sfile>:p'), ':h:h') . ',' . &runtimepath
filetype plugin on
runtime plugin/dsv.vim
syntax on
set lines=30 columns=60 scrolloff=0

func s:HeaderLines()
    let l:popup = w:dsv_popup
    return getbufline(winbufnr(l:popup), 1, '$')
endfunc

func s:Setup(header, ...)
    enew!
    let l:lines = [a:header]
    for l:i in range(1, 60)
        call add(l:lines, join(map(range(12), {_, c -> 'r' . l:i . 'c' . c}), "\t"))
    endfor
    call setline(1, l:lines)
    let b:dsv_header_lines = a:0 ? a:1 : 1
    setfiletype tsv
    redraw
endfunc

func s:Test_header_hidden_at_top()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    call assert_equal(0, get(w:, 'dsv_popup', 0))
endfunc

func s:Test_header_shown_when_scrolled()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    normal! 40Gzt
    call dsv#tsv#RefreshHeader()
    call assert_notequal(0, w:dsv_popup)
    call assert_match('^h0·\s\+|h1·', s:HeaderLines()[0])
endfunc

func s:Test_header_follows_horizontal_scroll()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    normal! 40Gzt
    call dsv#tsv#RefreshHeader()
    let l:before = s:HeaderLines()[0]
    normal! $
    redraw
    call dsv#tsv#RefreshHeader()
    let l:after = s:HeaderLines()[0]
    call assert_true(winsaveview().leftcol > 0)
    call assert_notequal(l:before, l:after)
    call assert_match('h11', l:after)
    call assert_notmatch('^h0', l:after)
    call assert_equal(winwidth(0) - getwininfo(win_getid())[0].textoff, strdisplaywidth(l:after))
    normal! 0
    redraw
    call dsv#tsv#RefreshHeader()
    call assert_equal(l:before, s:HeaderLines()[0])
endfunc

func s:Test_header_columns_aligned_with_text()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    normal! 40Gzt
    normal! 30zl
    call dsv#tsv#RefreshHeader()
    let l:leftcol = winsaveview().leftcol
    let l:row = substitute(getline(40), '\t', '', 'g')
    " First visible cell of header and text start in the same screen column
    let l:stops = b:dsv_stops
    let l:hdr = s:HeaderLines()[0]
    let l:col = 0
    let l:bounds = []
    for l:w in l:stops
        let l:col += l:w
        call add(l:bounds, l:col)
    endfor
    for l:b in l:bounds[:-2]
        if l:b > l:leftcol && l:b - l:leftcol < strdisplaywidth(l:hdr)
            call assert_equal('|', strcharpart(l:hdr, l:b - l:leftcol - 1, 1))
        endif
    endfor
endfunc

func s:Props()
    return filter(prop_list(1, {'bufnr': winbufnr(w:dsv_popup)}), 'v:val.type ==# "dsv_hl_TsvTestKey"')
endfunc

func s:Test_syntax_highlighting_is_carried_over()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    syntax clear
    syntax match TsvTestKey /h\d\+/
    highlight TsvTestKey ctermfg=red guifg=red
    normal! 40Gzt
    call dsv#tsv#RefreshHeader()
    let l:text = s:HeaderLines()[0]
    let l:props = s:Props()
    call assert_true(len(l:props) > 3)
    call assert_equal('h0', strpart(l:text, l:props[0].col - 1, l:props[0].length))
endfunc

func s:Test_syntax_highlighting_follows_horizontal_scroll()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    syntax clear
    syntax match TsvTestKey /h\d\+/
    normal! 40Gzt$
    redraw
    call dsv#tsv#RefreshHeader()
    let l:text = s:HeaderLines()[0]
    for l:prop in s:Props()
        call assert_match('^h\d\+$', strpart(l:text, l:prop.col - 1, l:prop.length))
    endfor
    call assert_match('h11', strpart(l:text, s:Props()[-1].col - 1, s:Props()[-1].length))
endfunc

func s:Test_tab_displayed_like_listchars()
    call s:Setup("a\tb")
    setlocal listchars=tab:<->
    normal! 40Gzt
    call dsv#tsv#RefreshHeader()
    call assert_match('^a<-*>b', s:HeaderLines()[0])
    setlocal nolist
    call dsv#tsv#RefreshHeader()
    call assert_match('^a\s\+b', s:HeaderLines()[0])
endfunc

func s:Test_popup_closed_with_window()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"))
    normal! 40Gzt
    call dsv#tsv#RefreshHeader()
    let l:popup = w:dsv_popup
    call dsv#header#Close()
    call assert_true(empty(popup_getpos(l:popup)))
    call assert_equal(0, w:dsv_popup)
endfunc

func s:Test_multiple_header_lines()
    call s:Setup(join(map(range(12), {_, c -> 'h' . c}), "\t"), 2)
    normal! 40Gzt
    call dsv#tsv#RefreshHeader()
    call assert_equal(2, len(s:HeaderLines()))
endfunc

execute "source " . fnamemodify(expand("<sfile>:p"), ":h") . "/harness.vim"
