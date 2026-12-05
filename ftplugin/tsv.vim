if exists("b:dsv_loaded")
   finish
endif
let b:dsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

augroup dsv
    autocmd! * <buffer>
    autocmd BufEnter,TextChanged,TextChangedI <buffer> call dsv#tsv#SetTabs()
    autocmd BufEnter,WinEnter,TextChanged,TextChangedI,VimResume <buffer> call dsv#tsv#RefreshHeader()
    autocmd BufLeave,BufWinLeave <buffer> call dsv#header#Close()
augroup END

call dsv#tsv#SetTabs()

setlocal noexpandtab
call dsv#tsv#RefreshHeader()

call dsv#cycle#Map()
call dsv#edit#Map()
