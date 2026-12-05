" Regression tests for the tab stop calculation. Run with test/run.sh
set nocompatible encoding=utf-8
let &runtimepath = fnamemodify(expand('<sfile>:p'), ':h:h') . ',' . &runtimepath
filetype plugin on

func s:Stops(lines, pad, align, ...)
    enew!
    let b:dsv_tabstop_pad = a:pad
    let b:dsv_tabstop_align = a:align
    let b:dsv_delim = a:0 ? a:1 : '\t'
    call setline(1, a:lines)
    call dsv#tsv#SetTabs()
    return &l:vartabstop
endfunc

func s:Reset()
    let g:dsv_tabstop_pad = 3
    let g:dsv_tabstop_align = 2
    let g:dsv_delim = '\t'
endfunc

let s:rows = ["abcd\tx\thello", "a\t\thi"]

func s:Test_defaults()
    call s:Reset()
    call assert_equal('8,4,8', s:Stops(s:rows, 3, 2))
endfunc

func s:Test_no_padding_no_alignment()
    call assert_equal('4,1,5', s:Stops(s:rows, 0, 1))
endfunc

func s:Test_padding_only()
    call assert_equal('7,4,8', s:Stops(s:rows, 3, 1))
    call assert_equal('5,2,6', s:Stops(s:rows, 1, 1))
endfunc

func s:Test_alignment_only()
    call assert_equal('4,2,6', s:Stops(s:rows, 0, 2))
    call assert_equal('4,4,8', s:Stops(s:rows, 0, 4))
endfunc

func s:Test_padding_and_alignment()
    call assert_equal('8,4,8', s:Stops(s:rows, 1, 4))
    call assert_equal('8,8,8', s:Stops(s:rows, 3, 8))
    call assert_equal('9,6,9', s:Stops(s:rows, 4, 3))
endfunc

func s:Test_exact_multiple_is_not_bumped()
    " width + pad is already a multiple of align
    call assert_equal('8', s:Stops(['abcde'], 3, 4))
    call assert_equal('12', s:Stops(['abcde'], 3, 6))
endfunc

func s:Test_widest_cell_across_all_lines_wins()
    call assert_equal('8,1', s:Stops(["a\tb", "abcdefgh\tb", "abc\tb"], 0, 1))
endfunc

func s:Test_ragged_rows()
    call assert_equal('1,1,2', s:Stops(["a", "a\tb", "a\tb\tcc"], 0, 1))
endfunc

func s:Test_empty_cells()
    call assert_equal('3,3', s:Stops(["\t", "\t"], 3, 1))
endfunc

func s:Test_wide_characters_use_display_width()
    " each CJK character is two cells wide
    call assert_equal('7,5', s:Stops(["日本\tab"], 3, 1))
endfunc

func s:Test_custom_delimiter()
    call assert_equal('7,6', s:Stops(["abcd,xy", "a,xyz"], 3, 1, ','))
    call assert_equal('8,6', s:Stops(["abcd,xy", "a,xyz"], 3, 2, ','))
endfunc

func s:Test_settings_are_read_on_every_call()
    call assert_equal('4', s:Stops(['a'], 3, 1))
    call assert_equal('6', s:Stops(['a'], 5, 1))
    call assert_equal('8', s:Stops(['a'], 5, 8))
endfunc

execute "source " . fnamemodify(expand("<sfile>:p"), ":h") . "/harness.vim"
