if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap

if !exists('b:tsv_delim') && !exists('g:tsv_delim')
    let b:tsv_delim = tsv#DetectDelim()
endif

augroup tsv
    autocmd! * <buffer>
    autocmd BufEnter,WinEnter,TextChanged,TextChangedI,VimResized <buffer> call tsv#PadRefresh()
    autocmd BufEnter,WinEnter,TextChanged,TextChangedI,VimResized,VimResume <buffer> call tsv#RefreshHeader()
    autocmd BufLeave,BufWinLeave <buffer> call tsv#HeaderClose()
augroup END

call tsv#PadRefresh()
call tsv#Header(get(b:, 'tsv_header_lines', 1))
