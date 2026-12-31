" vim -Nu NONE -es -S tests/run.vim   (nvim --clean --headless -S tests/run.vim)
let s:here = expand('<sfile>:p:h')
execute 'set rtp^=' . fnameescape(fnamemodify(s:here, ':h'))
runtime plugin/before_launch.vim
let v:errors = []

function! s:Got() abort
  return map(getqflist(), '[v:val.lnum, v:val.col, v:val.type, v:val.text]')
endfunction

let s:want = [
      \ [2, 1, 'W', 'no lang on <html>: a screen reader guesses the language'],
      \ [3, 1, 'E', 'no meta description: a search engine picks a sentence itself'],
      \ [3, 1, 'E', 'no viewport: a phone shows the wide page made small'],
      \ [4, 3, 'E', 'the title is still a default: Vite App'],
      \ [5, 3, 'E', 'noindex: search engines leave this page out'],
      \ [6, 3, 'E', 'og:image has to be a whole address, with https: /share.png'],
      \ [7, 3, 'E', 'this address works on your own computer only: http://localhost:3000/'],
      \ [11, 3, 'W', '2 h1 on this page'],
      \ [13, 6, 'E', 'left over: Lorem ipsum'],
      \ [14, 84, 'E', 'nothing stands at gone.html#x'],
      \ [14, 115, 'E', 'nothing stands at /img/'],
      \ [15, 3, 'W', 'a link that leads nowhere'],
      \ [16, 32, 'E', 'nothing stands at img/b.png'],
      \ [16, 32, 'W', 'a picture without alt: write what it shows, or alt="" when it is decoration'],
      \ [19, 3, 'W', 'an address of a preview or test site: https://my-app.vercel.app/x'],
      \ ]

" A folder: every mistake at its place, the good pages without one, a partial not asked for a head
execute 'BeforeLaunch' fnameescape(s:here . '/site')
let s:got = getqflist()
call assert_equal(16, len(s:got))
call assert_equal(s:want, filter(s:Got(), 'v:val[3] !~# "127.0.0.1"'))
call assert_equal(['_nav.html', 'index.html'], uniq(sort(map(copy(s:got), 'fnamemodify(bufname(v:val.bufnr), ":t")'))))

" The page in front of you: the same, but for the link that counts from the root
execute 'edit' fnameescape(s:here . '/site/index.html')
BeforeLaunch
call assert_equal(filter(copy(s:want), 'v:val[3] !=# "nothing stands at /img/"'), s:Got())
cfirst
call assert_equal([2, 1], [line('.'), col('.')])

" A good page empties the list
execute 'edit' fnameescape(s:here . '/site/good.html')
BeforeLaunch
call assert_equal([], getqflist())

function! s:Words(html) abort
  return map(before_launch#Look(a:html, '', ''), 'v:val[2]')
endfunction
for s:text in ['', '<', '</', '<a', '<a href=', '<a href="', '<html><head><title>', '<p <b>>', '<!--', '<!', '</script></svg>', '<script>', 'é < è']
  call before_launch#Look(s:text, s:here, s:here)
endfor
call assert_equal(['left over: TODO'], s:Words('<svg/><p>TODO</p>'))
call assert_equal(['left over: TODO'], s:Words('1 < 2 <p>TODO todo</p>'))
call assert_equal([], s:Words('<svg><svg></svg>TODO</svg><!-- TODO --><script>"</b> TODO"</script>'))
call assert_equal(['words of an example: Your company here'], s:Words('<a href="{{ url }}">x</a><p>Your company here</p>'))
call assert_equal(['a link that leads nowhere', 'a link that leads nowhere'], s:Words("<A HREF = '#' >y</A><a\nhref>z</a><a href=# onclick='x()'>q</a>"))
call assert_equal([], s:Words('<html><head><meta http-equiv="Refresh" content="0; url=/new"></head></html>'))

" An address with letters written as numbers
let s:folder = tempname()
call mkdir(s:folder)
call writefile([''], s:folder . '/é b.html')
call assert_equal(1, len(before_launch#Look('<a href="%C3%A9%20b.html">x</a><a href="%C3%A8.html">x</a>', s:folder, '')))

call writefile(empty(v:errors) ? ['ok'] : v:errors, s:here . '/result.txt')
if empty(v:errors) | qall! | else | cquit! | endif
