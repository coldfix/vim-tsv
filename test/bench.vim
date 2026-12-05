" Timing harness, run with test/bench.sh
set nocompatible encoding=utf-8
let &runtimepath = fnamemodify(expand('<sfile>:p'), ':h:h') . ',' . &runtimepath
filetype plugin on
runtime plugin/tsv.vim
syntax on
set lines=50 columns=120 scrolloff=0

let s:ft = $TSV_BENCH_FT
let s:rounds = str2nr($TSV_BENCH_ROUNDS)
let s:sep = s:ft ==# 'csv' ? ',' : "\t"
let s:out = []

func s:Setup()
    enew!
    if $TSV_BENCH_FILE !=# ''
        call setline(1, readfile($TSV_BENCH_FILE))
        execute 'setfiletype ' . s:ft
        redraw
        return
    endif
    let l:lines = []
    for l:i in range(str2nr($TSV_BENCH_LINES))
        call add(l:lines, join(map(range(12), {_, c -> 'r' . l:i . 'c' . c}), s:sep))
    endfor
    call setline(1, l:lines)
    let b:tsv_header_lines = 1
    execute 'setfiletype ' . s:ft
    redraw
endfunc

" Average milliseconds per call of <Fn> over the rounds.
func s:Time(name, Fn)
    let l:start = reltime()
    for l:i in range(s:rounds)
        call a:Fn(l:i)
    endfor
    let l:ms = reltimefloat(reltime(l:start)) * 1000 / s:rounds
    call add(s:out, printf('%-24s %8.2f ms/event  (%s, %d lines)', a:name, l:ms, s:ft, line('$')))
endfunc

func s:Scenarios()
    if $TSV_BENCH_FILE !=# ''
        call s:Time('scroll down (winrestview)', {i -> execute('call winrestview({"topline": 1 + i * 2, "lnum": 1 + i * 2}) | redraw | doautocmd WinScrolled')})
        return
    endif
    call s:Time('scroll down (ctrl-e)', {i -> execute('execute "normal! \<C-e>" | doautocmd WinScrolled')})
    call s:Time('jump far', {i -> execute('execute "normal! " . (1 + (i * 197) % 19000) . "G" | doautocmd WinScrolled')})
    call s:Time('horizontal scroll', {i -> execute('execute "normal! 5zl" | doautocmd WinScrolled')})
    call s:Time('edit (TextChanged)', {i -> execute('doautocmd TextChanged')})
    call s:Time('redraw only', {i -> execute('redraw')})
endfunc

execute 'profile start ' . $TSV_BENCH_PROFILE
profile func *
call s:Setup()
call s:Scenarios()
profile stop
call writefile(s:out, $TSV_BENCH_OUT)
quit!
