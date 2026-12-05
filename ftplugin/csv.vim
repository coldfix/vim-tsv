if exists("b:dsv_loaded")
   finish
endif
let b:dsv_loaded = 1

setlocal nowrap

if !exists('b:dsv_delim') && !exists('g:dsv_delim')
    let b:dsv_delim = dsv#csv#DetectDelim()
endif

augroup dsv
    autocmd! * <buffer>
    autocmd BufEnter,WinEnter,TextChanged,TextChangedI <buffer> call dsv#csv#PadRefresh()
    autocmd BufEnter,WinEnter,TextChanged,TextChangedI,VimResume <buffer> call dsv#csv#RefreshHeader()
    autocmd BufLeave,BufWinLeave <buffer> call dsv#header#Close()
augroup END

call dsv#csv#PadRefresh()
call dsv#csv#RefreshHeader()

command! -buffer -nargs=1 DsvHeaderLines call dsv#header#SetLines(str2nr(<q-args>))

call dsv#cycle#Map()
call dsv#edit#Map()
