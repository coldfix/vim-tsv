" Unit tests for script-local helpers. Run with test/run.sh
set nocompatible encoding=utf-8
let &runtimepath = fnamemodify(expand('<sfile>:p'), ':h:h') . ',' . &runtimepath
filetype plugin on
syntax on

" Funcref to the script-local function <name> of autoload/dsv/<file>.vim.
func s:Fn(file, name)
    let l:path = 'autoload/dsv/' . a:file . '.vim'
    execute 'runtime' l:path
    for l:s in getscriptinfo()
        if l:s.name =~# escape(l:path, '.') . '$'
            return function('<SNR>' . l:s.sid . '_' . a:name)
        endif
    endfor
    throw 'script not loaded: ' . l:path
endfunc

func s:Test_common_ColumnWidths()
    call assert_equal([8, 4], s:Fn('common', 'ColumnWidths')(['abcd', 'x'], 3, 2))
    call assert_equal([2, 3], s:Fn('common', 'ColumnWidths')(['a', "\u4e2d"], 1, 1))
endfunc

func s:Test_common_MergeMax()
    let l:counts = [1, 5]
    call s:Fn('common', 'MergeMax')(l:counts, [3, 2, 7])
    call assert_equal([3, 5, 7], l:counts)
endfunc

func s:Test_common_LineWidths()
    let l:Widths = s:Fn('common', 'LineWidths')
    call assert_equal([8, 4], l:Widths("abcd\tx", ["\t", 3, 2]))
    call assert_equal([8, 4], l:Widths("abcd\tx", ["\t", 3, 2]))
    call assert_equal([5, 2], l:Widths("abcd\tx", ["\t", 1, 1]))
endfunc

func s:Test_csv_Span()
    call assert_equal([3, 4, 5], s:Fn('csv', 'Span')(3, 5))
    call assert_equal([], s:Fn('csv', 'Span')(5, 3))
endfunc

func s:Test_csv_Fill()
    call assert_equal([[';', ' ', ' '], 'G'], s:Fn('csv', 'Fill')(';', 3, 'G'))
endfunc

func s:Test_csv_PadLine()
    enew!
    call setline(1, 'a;b')
    call s:Fn('csv', 'PadType')()
    call s:Fn('csv', 'PadLine')(1, [4], ';')
    call assert_equal([3, 3], map(prop_list(1), 'v:val.col'))
endfunc

func s:Test_tsv_TabChars()
    setlocal nolist
    call assert_equal(['', ' ', ''], s:Fn('tsv', 'TabChars')())
    setlocal list listchars=tab:>-
    call assert_equal(['>', '-', ''], s:Fn('tsv', 'TabChars')())
    setlocal listchars=tab:>-<
    call assert_equal(['>', '-', '<'], s:Fn('tsv', 'TabChars')())
    setlocal nolist listchars&
endfunc

func s:Test_tsv_TabCells()
    let l:Cells = s:Fn('tsv', 'TabCells')
    call assert_equal([' ', ' ', ' '], l:Cells(3, ['', ' ', '']))
    call assert_equal(['>'], l:Cells(1, ['>', '-', '<']))
    call assert_equal(['>', '-', '-', '<'], l:Cells(4, ['>', '-', '<']))
    call assert_equal(['>', '-', '-'], l:Cells(3, ['>', '-', '']))
endfunc

func s:Test_tsv_Fill()
    let l:Fill = s:Fn('tsv', 'TabFill')
    call assert_equal([[' ', ' '], 'W'], l:Fill('\t', 2, 'W', ['', ' ', ''], 'G'))
    call assert_equal([['>', '-'], 'G'], l:Fill('\t', 2, 'W', ['>', '-', ''], 'G'))
endfunc

func s:Test_header_ExpandLine()
    enew!
    call setline(1, "a\tb")
    let l:Fill = {ch, w, g -> [repeat(['_'], w), g]}
    let l:cells = s:Fn('header', 'ExpandLine')(1, [4, 4], 100, '\t', l:Fill)
    call assert_equal(['a', '_', '_', '_', 'b'], map(copy(l:cells), 'v:val.text'))
    call assert_equal([v:true, v:false, v:false, v:true, v:true], map(copy(l:cells), 'v:val.end'))
    let l:cells = s:Fn('header', 'ExpandLine')(1, [4, 4], 2, '\t', l:Fill)
    call assert_equal(['a', '_', '_', '_'], map(l:cells, 'v:val.text'))
endfunc

func s:Cells(text, group)
    return map(split(a:text, '\zs'), {_, c -> {'text': c, 'group': a:group, 'end': v:true}})
endfunc

func s:Test_header_CropCells()
    let l:cells = s:Cells('abcdef', '')
    call assert_equal(['c', 'd', 'e'], map(s:Fn('header', 'CropCells')(l:cells, 2, 3), 'v:val.text'))
endfunc

func s:Test_header_CellsToPopupLine()
    let l:cells = s:Cells('ab', 'Comment') + s:Cells('c', '')
    let l:line = s:Fn('header', 'CellsToPopupLine')(l:cells, 5)
    call assert_equal('abc  ', l:line.text)
    call assert_equal([{'col': 1, 'length': 2, 'type': 'dsv_hl_Comment'}], l:line.props)
endfunc

func s:Test_header_ColorAttr()
    let l:Attr = s:Fn('header', 'ColorAttr')
    call assert_equal(' guifg=#fff', l:Attr('gui', 'fg', '#fff'))
    call assert_equal('', l:Attr('gui', 'fg', ''))
    call assert_equal('', l:Attr('gui', 'fg', '-1'))
endfunc

func s:Test_header_PopupOptions()
    let l:info = {'width': 50, 'textoff': 4, 'winrow': 2, 'wincol': 3}
    let l:opts = s:Fn('header', 'PopupOptions')(l:info, 2)
    call assert_equal([46, 46, 2, 7, 2], [l:opts.minwidth, l:opts.maxwidth, l:opts.minheight, l:opts.col, l:opts.line])
endfunc

execute "source " . fnamemodify(expand("<sfile>:p"), ":h") . "/harness.vim"
