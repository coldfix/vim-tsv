" Shared test runner: runs every s:Test_* function of the sourcing script.
let s:out = []
let s:failed = 0
let s:names = []
call substitute(execute('function /Test_'), '<SNR>\d\+_Test_\w\+', '\=add(s:names, submatch(0))', 'g')
for s:name in sort(s:names)
    let v:errors = []
    try
        call function(s:name)()
    catch
        call add(v:errors, 'Exception: ' . v:exception . ' @ ' . v:throwpoint)
    endtry
    if empty(v:errors)
        call add(s:out, 'ok   ' . s:name)
    else
        let s:failed += 1
        call add(s:out, 'FAIL ' . s:name)
        call extend(s:out, map(copy(v:errors), '"     " . v:val'))
    endif
endfor
call writefile(s:out, $TSV_TEST_OUT)
execute s:failed ? 'cquit' : 'quit!'
