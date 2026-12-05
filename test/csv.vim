" Regression tests for CSV alignment. Run with test/run.sh
set nocompatible encoding=utf-8
let &runtimepath = fnamemodify(expand('<sfile>:p'), ':h:h') . ',' . &runtimepath
filetype plugin on
runtime plugin/dsv.vim
set lines=30 columns=60

func s:Setup(lines)
    enew!
    call setline(1, a:lines)
    setfiletype csv
    redraw
endfunc

func s:Pads(lnum)
    return [len(prop_list(a:lnum))]
endfunc

func s:Test_detects_semicolon()
    call s:Setup(['a;b,c;d', 'e;f'])
    call assert_equal(';', b:dsv_delim)
endfunc

func s:Test_detects_comma()
    call s:Setup(['a,b', 'cc,d'])
    call assert_equal(',', b:dsv_delim)
endfunc

func s:Test_pads_after_delimiter()
    call s:Setup(['a;b', 'abcd;b'])
    " width = 4 + pad 3 = 7 -> aligned to 8; minus text and delimiter
    call assert_equal([6], s:Pads(1))
    call assert_equal([3], s:Pads(2))
    call assert_equal(3, prop_list(1)[0].col)
endfunc

func s:Test_file_is_not_modified()
    call s:Setup(['a;b', 'abcd;b'])
    call assert_equal(['a;b', 'abcd;b'], getline(1, '$'))
endfunc

func s:Test_updates_on_change()
    call s:Setup(['a;b', 'a;b'])
    call setline(2, 'abcdefgh;b')
    doautocmd TextChanged
    call assert_equal([10], s:Pads(1))
endfunc
func s:Test_header_shown_when_scrolled()
    call s:Setup(['h1;h2'] + map(range(60), {_, i -> 'abcd;' . i}))
    normal! 40Gzt
    call dsv#csv#RefreshHeader()
    call assert_match('^h1;     h2', getbufline(winbufnr(w:dsv_popup), 1)[0])
endfunc

" w0/w$ are transient after scrolling past the end: only lines that were
" measured may be padded (otherwise a pad becomes negative)
func s:Test_scrolled_past_end()
    set scrolloff=7
    call s:Setup(map(range(98), {_, i -> 'a;b'}) + ['abcdefghijklmnopqrstuvwxyz;b', 'a;b'])
    normal! G
    execute "normal! \<PageDown>"
    call dsv#csv#PadRefresh()
    call assert_equal([], v:errors)
    set scrolloff&
endfunc

func s:AllProps()
    return map(range(1, line('$')), {_, l -> prop_list(l)})
endfunc

" Incremental padding must give the same props as a from-scratch pad.
func s:Test_scroll_matches_full_pad()
    call s:Setup(map(range(100), {_, i -> 'abcd;' . i}))
    for l:key in ["\<C-e>", "\<C-e>\<C-e>\<C-e>", "\<C-y>", "20\<C-e>"]
        execute "normal! " . l:key
        call dsv#csv#PadRefresh()
        let l:inc = s:AllProps()
        call prop_remove({'type': 'dsv_pad', 'all': v:true}, 1, line('$'))
        unlet b:dsv_stops_key b:dsv_pad_last
        call dsv#csv#PadRefresh()
        call assert_equal(s:AllProps(), l:inc)
    endfor
endfunc

func s:Test_tab_cycles_columns()
    call s:Setup(['a;bb;c'])
    normal! gg0
    call feedkeys("\<Tab>", "x")
    call assert_equal(3, col('.'))
    call feedkeys("\<Tab>\<Tab>", "x")
    call assert_equal(1, col('.'))
    call feedkeys("\<S-Tab>", "x")
    call assert_equal(6, col('.'))
endfunc

func s:Test_column_edits()
    call s:Setup(['a;b;c', 'd;e;f'])
    normal! gg0
    call feedkeys("\<Tab>\<C-k>d", "x")
    call assert_equal(['a;c', 'd;f'], getline(1, 2))
    call feedkeys("\<C-k>i", "x")
    call assert_equal(['a;;c', 'd;;f'], getline(1, 2))
    call assert_equal(3, col('.'))
    call feedkeys("\<C-k>\<Right>", "x")
    call assert_equal(['a;c;', 'd;f;'], getline(1, 2))
    call s:Setup(['a;b;c'])
    normal! $
    call feedkeys("\<C-k>\<Left>", "x")
    call assert_equal(['a;c;b'], getline(1, 1))
    call assert_equal(3, col('.'))
    call feedkeys("\<C-k>a", "x")
    call assert_equal(['a;c;;b'], getline(1, 1))
endfunc

execute "source " . fnamemodify(expand("<sfile>:p"), ":h") . "/harness.vim"
