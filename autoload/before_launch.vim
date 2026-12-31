" The checks behind :BeforeLaunch. It reads text and files, changes nothing and opens no connection.
" License: MIT

let s:save_cpo = &cpo
set cpo&vim

let s:default = '\c^\%(vite\%( app\| + [[:alnum:]+ ]\+\)\=\|create next app\|react app\|home\%( \=page\)\=\|untitled\%( document\)\=\|document\|index\)$'
let s:own = '\c^\%(\%(https\=:\)\=//\%(localhost\|127\.0\.0\.1\|0\.0\.0\.0\|\[::1\]\|[[:alnum:]_.-]\+\.\%(test\|local\|localhost\)\)\%([:/?#]\|$\)\|file:\)'
let s:preview = '\c^\%(https\=:\)\=//[^/?#]*\%(\.vercel\.app\|\.netlify\.app\|\.pages\.dev\|\.ngrok\%(-free\)\=\.app\|\.ngrok\.io\|\.trycloudflare\.com\)'
" {{ x }}, {% x %}, <%= x %>, ${x}: a template fills these in, nobody can say with what
let s:filled_in = '{{\|{%\|<%\|\${\|<?\|{#'
" "todo" is Spanish for "all", so only the capitals count
let s:left_over = '\%(\c\<lorem ipsum\>\)'
let s:notes = '\C\<\%(TODO\|FIXME\)\>'
let s:example = '\cyour \%(company\|product\|tagline\) here\|john doe\|jane doe\|acme inc'
let s:silent = ['script', 'style', 'noscript', 'template', 'svg']
let s:raw = ['script', 'style', 'title', 'textarea']
let s:scripted = ['onclick', 'role', '@click', 'x-on:click', 'data-toggle', 'data-bs-toggle']
let s:tag = '<!--\|<[!?]\|</\=\a\%([^"''>]\|\n\|"\_[^"]*"\|''\_[^'']*''\)*>'
let s:attr = '\([^[:space:]"''>/=]\+\)\%(\_s*=\_s*\("\_[^"]*"\|''\_[^'']*''\|[^[:space:]"''>]\+\)\)\='

function! s:Attrs(text) abort
  let attrs = {}
  let at = 0
  while 1
    let m = matchlist(a:text, s:attr, at)
    if empty(m)
      return attrs
    endif
    let at = matchend(a:text, s:attr, at)
    let key = tolower(m[1])
    if !has_key(attrs, key)
      let attrs[key] = substitute(substitute(m[2], '^["'']\|["'']$', '', 'g'), '&amp;', '\&', 'g')
    endif
  endwhile
endfunction

" The tags and the words that a visitor gets, each with its byte in the text.
function! s:Read(html) abort
  let page = {'tags': [], 'words': [], 'title': {}}
  let [at, silent, depth, size] = [0, '', 0, strlen(a:html)]
  while at < size
    let [found, start, end] = matchstrpos(a:html, s:tag, at)
    let stop = start < 0 ? size : start
    if silent ==# '' && stop > at
      call add(page.words, [strpart(a:html, at, stop - at), at])
    endif
    if start < 0
      break
    endif
    let at = end
    if found ==# '<!--' || found ==# '<!' || found ==# '<?'
      let close = found ==# '<!--' ? '-->' : '>'
      let next = stridx(a:html, close, end)
      let at = next < 0 ? size : next + strlen(close)
      continue
    endif
    let name = tolower(matchstr(found, '^</\=\zs[^[:space:]/>]*'))
    let itself = found =~# '/\_s*>$'
    if found[1] ==# '/'
      if name ==# silent
        let depth -= 1
        let silent = depth ? silent : ''
      endif
      continue
    endif
    let raw_end = -1
    if index(s:raw, name) >= 0
      let raw_end = match(a:html, '\c</' . name, end)
      let raw_end = raw_end < 0 ? size : raw_end
      let at = raw_end
    endif
    if silent !=# ''
      let depth += name ==# silent && !itself
      continue
    endif
    let tag = {'name': name, 'at': start, 'attrs': s:Attrs(strpart(found, strlen(name) + 1))}
    call add(page.tags, tag)
    if index(s:silent, name) >= 0 && (raw_end >= 0 || !itself)
      let [silent, depth] = [name, 1]
    elseif raw_end >= 0
      let words = strpart(a:html, end, raw_end - end)
      call add(page.words, [words, end])
      if name ==# 'title' && empty(page.title)
        let page.title = {'text': trim(substitute(words, '\_s\+', ' ', 'g')), 'at': start}
      endif
    endif
  endwhile
  return page
endfunction

" Whether an address leads to a file that isn't there.
function! s:Missing(address, folder, root) abort
  let path = matchstr(a:address, '^[^?#]*')
  if path ==# '' || a:address =~? '^\%([a-z][a-z0-9+.-]*:\|//\)' || path[0] ==# '/' && a:root ==# ''
    return 0
  endif
  let path = substitute(path, '%\(\x\x\)', '\=eval("\"\\x" . submatch(1) . "\"")', 'g')
  let path = simplify(path[0] ==# '/' ? a:root . path : a:folder . '/' . path)
  let path = substitute(path, '/$', '', '')
  if isdirectory(path)
    return !filereadable(path . '/index.html') && !filereadable(path . '/index.htm')
  endif
  return !filereadable(path) && !filereadable(path . '.html')
endfunction

" What is found in a text: a list of [byte, type, words]. Type E hurts a launch, W needs your judgment.
" folder is where the page stands, root the folder that becomes the site. Both may be empty.
function! before_launch#Look(html, folder, root) abort
  let page = s:Read(a:html)
  let found = []
  let meta = {}
  let first = {}
  let h1 = []
  let sends_on = 0
  for tag in page.tags
    let first[tag.name] = get(first, tag.name, tag)
    if tag.name ==# 'h1'
      call add(h1, tag.at)
    elseif tag.name ==# 'meta'
      let sends_on = sends_on || get(tag.attrs, 'http-equiv', '') ==? 'refresh'
      let name = tolower(get(tag.attrs, 'property', get(tag.attrs, 'name', '')))
      if name !=# '' && !has_key(meta, name)
        let meta[name] = [trim(get(tag.attrs, 'content', '')), tag.at]
      endif
    endif
  endfor

  " A layout or a partial has no head of its own: what it lacks may stand somewhere else
  if has_key(first, 'html') && has_key(first, 'head') && !sends_on
    let top = first.head.at
    let title = get(page.title, 'text', '')
    if title ==# ''
      call add(found, [get(page.title, 'at', top), 'E', 'no title: the browser tab and the search result show the address'])
    elseif title =~# s:default
      call add(found, [page.title.at, 'E', 'the title is still a default: ' . title])
    endif
    for [name, words] in [['description', 'no meta description: a search engine picks a sentence itself'],
          \ ['viewport', 'no viewport: a phone shows the wide page made small']]
      let [value, at] = get(meta, name, ['', top])
      if value ==# ''
        call add(found, [at, 'E', words])
      endif
    endfor
    let [picture, at] = get(meta, 'og:image', get(meta, 'og:image:url', get(meta, 'twitter:image', ['', top])))
    if picture ==# ''
      call add(found, [at, 'E', 'no og:image: a shared link shows no picture'])
    elseif picture !~# s:filled_in && picture !~? '^https\=://'
      call add(found, [at, 'E', 'og:image has to be a whole address, with https: ' . picture])
    endif
    if get(first.html.attrs, 'lang', '') ==# ''
      call add(found, [first.html.at, 'W', 'no lang on <html>: a screen reader guesses the language'])
    endif
    if len(h1) != 1
      call add(found, [get(h1, 1, top), 'W', (empty(h1) ? 'no' : len(h1)) . ' h1 on this page'])
    endif
  endif
  for name in ['robots', 'googlebot']
    let [value, at] = get(meta, name, ['', 0])
    if value =~? 'noindex'
      call add(found, [at, 'E', 'noindex: search engines leave this page out'])
    endif
  endfor

  for tag in page.tags
    let attrs = tag.attrs
    for key in ['href', 'src', 'action', 'content']
      let value = trim(get(attrs, key, ''))
      if value ==# '' || value =~# s:filled_in
        continue
      endif
      if value =~# s:own
        call add(found, [tag.at, 'E', 'this address works on your own computer only: ' . value])
      elseif key !=# 'content' && value =~# s:preview
        call add(found, [tag.at, 'W', 'an address of a preview or test site: ' . value])
      elseif a:folder !=# '' && (key ==# 'src' || key ==# 'href' && index(['a', 'link', 'area'], tag.name) >= 0)
            \ && s:Missing(value, a:folder, a:root)
        call add(found, [tag.at, 'E', 'nothing stands at ' . value])
      endif
    endfor
    if tag.name ==# 'a' && has_key(attrs, 'href') && trim(attrs.href) =~# '^#\=$'
          \ && empty(filter(copy(s:scripted), 'has_key(attrs, v:val)'))
      call add(found, [tag.at, 'W', 'a link that leads nowhere'])
    elseif tag.name ==# 'img' && !has_key(attrs, 'alt')
      call add(found, [tag.at, 'W', 'a picture without alt: write what it shows, or alt="" when it is decoration'])
    endif
  endfor

  for [words, start] in page.words
    for [pattern, type, name] in [[s:left_over, 'E', 'left over'], [s:notes, 'W', 'left over'], [s:example, 'W', 'words of an example']]
      let [text, from, to] = matchstrpos(words, pattern)
      while from >= 0
        call add(found, [start + from, type, name . ': ' . text])
        let [text, from, to] = matchstrpos(words, pattern, to)
      endwhile
    endfor
  endfor
  return sort(found, {a, b -> a[0] == b[0] ? 0 : a[0] > b[0] ? 1 : -1})
endfunction

" The findings of one page as items of the quickfix list.
function! s:Items(lines, where, folder, root) abort
  let items = []
  let [line, start] = [0, 0]
  for [at, type, text] in before_launch#Look(join(a:lines, "\n"), a:folder, a:root)
    while line < len(a:lines) - 1 && start + strlen(a:lines[line]) < at
      let start += strlen(a:lines[line]) + 1
      let line += 1
    endwhile
    call add(items, extend({'lnum': line + 1, 'col': at - start + 1, 'type': type, 'text': text}, a:where))
  endfor
  return items
endfunction

" :BeforeLaunch reads the page in front of you, :BeforeLaunch {folder} every page in a folder.
function! before_launch#Run(path) abort
  let items = []
  let pages = 1
  if a:path ==# ''
    let folder = expand('%') ==# '' ? '' : expand('%:p:h')
    let items = s:Items(getline(1, '$'), {'bufnr': bufnr('%')}, folder, '')
  else
    let root = substitute(fnamemodify(expand(a:path), ':p'), '[/\\]$', '', '')
    if !isdirectory(root)
      echohl ErrorMsg | echomsg 'BeforeLaunch: there is no folder ' . a:path | echohl None
      return
    endif
    let files = filter(globpath(root, '**/*.htm*', 1, 1), 'v:val =~? "\\.html\\=$" && v:val !~# "[/\\\\]\\%(node_modules\\|bower_components\\|vendor\\)[/\\\\]"')
    let pages = len(files)
    for file in files
      let items += s:Items(readfile(file), {'filename': file}, fnamemodify(file, ':h'), root)
    endfor
  endif
  let title = 'BeforeLaunch ' . (a:path ==# '' ? expand('%') : a:path)
  call setqflist([], ' ', {'items': items, 'title': title})
  if empty(items)
    cclose
  else
    copen
  endif
  let mend = len(filter(copy(items), 'v:val.type ==# "E"'))
  redraw
  echomsg printf('%d page%s read, %d to mend, %d to look at', pages, pages == 1 ? '' : 's', mend, len(items) - mend)
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
