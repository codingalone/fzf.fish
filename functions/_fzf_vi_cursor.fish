function _fzf_vi_cursor --description "Set the terminal cursor shape for fzf vi-mode (normal=block, insert=line)."
    # Emit a DECSCUSR escape sequence straight to the controlling terminal so the
    # cursor shape reflects the current fzf mode, mirroring fish's own vi cursor.
    # This is invoked from fzf bindings via execute-silent, which runs under
    # SHELL=fish (set by _fzf_wrapper), so this autoloaded function is available.
    # fish's printf interprets \e/\033 as ESC.
    switch $argv[1]
        case normal
            printf '\033[2 q' >/dev/tty # steady block
        case insert
            printf '\033[6 q' >/dev/tty # steady bar
    end
end
