if exists("b:tsv_loaded")
   finish
endif
let b:tsv_loaded = 1

setlocal nowrap
setlocal list
setlocal listchars=tab:·\ \|

augroup tsv
    autocmd! * <buffer>
    autocmd FileType tsv,csv call tsv#Refresh()
    autocmd BufEnter,BufRead,BufWinEnter,WinEnter <buffer> call tsv#Refresh()
    autocmd TextChanged,TextChangedI <buffer> call tsv#SetTabs()
    autocmd BufWinLeave <buffer> call tsv#CloseHeader()
augroup END

if !exists('g:tsv_global_loaded')
    let g:tsv_global_loaded = 1
    augroup tsv_global
        autocmd!
        autocmd WinScrolled,WinResized * if tsv#IsTsv() | call tsv#Refresh() | endif
        autocmd WinClosed * call tsv#OnWinClosed(str2nr(expand('<amatch>')))
        autocmd BufEnter * call tsv#CheckHeader()
        autocmd ColorScheme * call tsv#Highlight()
    augroup END
endif

setlocal noexpandtab
call tsv#Refresh()

command! -buffer -bang -nargs=? -range=% TsvInsertColumn call tsv#InsertColumn(<bang>0, <q-args> == '' ? 1 : str2nr(<q-args>), <line1>, <line2>)
command! -buffer -nargs=? -range=% TsvDeleteColumn call tsv#DeleteColumn(<q-args> == '' ? 1 : str2nr(<q-args>), <line1>, <line2>)

nnoremap <silent> <buffer> <Plug>(tsv-insert-column-before) :<C-u>call tsv#InsertColumn(0, v:count1)<CR>
nnoremap <silent> <buffer> <Plug>(tsv-insert-column-after) :<C-u>call tsv#InsertColumn(1, v:count1)<CR>
nnoremap <silent> <buffer> <Plug>(tsv-delete-column) :<C-u>call tsv#DeleteColumn(v:count1)<CR>
nnoremap <silent> <buffer> <Plug>(tsv-next-column) :<C-u>call tsv#NextColumn(v:count1)<CR>
nnoremap <silent> <buffer> <Plug>(tsv-prev-column) :<C-u>call tsv#PrevColumn(v:count1)<CR>

if !exists('g:tsv_no_mappings')
    nmap <buffer> <Tab> <Plug>(tsv-next-column)
    nmap <buffer> <S-Tab> <Plug>(tsv-prev-column)
    nmap <buffer> <LocalLeader>i <Plug>(tsv-insert-column-before)
    nmap <buffer> <LocalLeader>a <Plug>(tsv-insert-column-after)
    nmap <buffer> <LocalLeader>d <Plug>(tsv-delete-column)
endif
