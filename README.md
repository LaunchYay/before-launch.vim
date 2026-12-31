# before-launch.vim

`:BeforeLaunch` names what a visitor, a chat app or a search engine would trip over in your HTML, each at its place in the quickfix list.

```
index.html|4 col 3 error| the title is still a default: Vite App
index.html|5 col 3 error| noindex: search engines leave this page out
index.html|7 col 3 error| this address works on your own computer only: http://localhost:3000/
index.html|14 col 84 error| nothing stands at gone.html#x
index.html|15 col 3 warning| a link that leads nowhere
```

- `:BeforeLaunch` reads the page in front of you, saved or not
- `:BeforeLaunch public` reads every page in a folder, such as `dist`, `public` or `_site`

It reads and changes nothing, opens no connection and needs nothing beside Vim. `:help before_launch` has the list of what it names.

## Install

Vim 8.2 or newer, or Neovim. With vim-plug:

```vim
Plug 'LaunchYay/before-launch.vim'
```

Without a plugin manager:

```sh
git clone https://github.com/LaunchYay/before-launch.vim ~/.vim/pack/launchyay/start/before-launch.vim
```

It adds one command and no mapping.

## In a workflow

The same checks as a command that ends with 1 when there is something to mend: [`cargo install before-launch`](https://crates.io/crates/before-launch).

## Who makes it

[LaunchYay](https://launchyay.com), where founders launch together every Tuesday. An AI agent helped to write it. The same check for a page that is online stands at [launchyay.com/check](https://launchyay.com/check). MIT license.
