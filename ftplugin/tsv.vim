if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

augroup tsv
    autocmd! * <buffer>
    autocmd BufEnter,TextChanged,TextChangedI <buffer> call tsv#SetTabs()
    autocmd BufEnter,WinEnter,TextChanged,TextChangedI,VimResized,VimResume <buffer> call tsv#RefreshHeader()
    autocmd BufLeave,BufWinLeave <buffer> call tsv#HeaderClose()
augroup END

call tsv#SetTabs()

setlocal noexpandtab
call tsv#Header(get(b:, 'tsv_header_lines', 1))
