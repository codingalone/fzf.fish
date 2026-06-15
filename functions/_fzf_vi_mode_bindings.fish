function _fzf_vi_mode_bindings --description "Emit fzf --bind tokens for a modal, vi-like interface, only when fish is in vi key-binding mode."
    # This feature is active ONLY when fish itself is in vi key-binding mode.
    # In any other binding mode (default/emacs), emit nothing so that fzf.fish
    # behaves EXACTLY as before -- no extra binds, no behavior change.
    test "$fish_key_bindings" = fish_vi_key_bindings; or return 0

    # Documented opt-out: even in fish vi mode, users can disable the feature
    # entirely by setting this variable (see README).
    set --query fzf_disable_vi_mode; and return 0

    # The set of keys that act in NORMAL mode but must type literally in INSERT
    # mode. We toggle between the two modes by unbinding (INSERT: keys type
    # normally) and rebinding (NORMAL: keys act). d and c are vim operators
    # (dd, cc) handled by _fzf_vi_op.
    #
    # NOTE on syntax (verified against fzf 0.72):
    #   - The "start:" event fires once at fzf startup; we use it to put all
    #     modal keys into the unbound INSERT state immediately.
    #   - Inside unbind(...)/rebind(...), keys are comma-separated and the "/"
    #     key is written literally (fzf accepts the literal slash here).
    #   - Multiple actions on one binding are joined with "+".
    #   - rebind(...) restores the key:action bindings declared elsewhere in
    #     this same --bind list (fzf retains them while unbound).
    #
    # IMPORTANT on quoting: tokens that reference $FZF_INPUT_STATE are written so
    # the variable reaches fzf as a literal and is evaluated at fzf runtime (via
    # SHELL=fish, set by _fzf_wrapper), NOT interpolated now by fish. In
    # contrast, $modal_keys and $sid below ARE interpolated now (at construction).
    set --local modal_keys 'j,k,h,l,i,a,/,q,g,G,x,s,d,c'

    # Stable, per-session id for the operator-pending marker file. $fish_pid is
    # the launching shell's PID; baking it in keeps the marker path constant
    # across keypresses within one fzf session yet unique per shell.
    set --local sid $fish_pid

    # Returning to INSERT mode: re-enable search, unbind the modal keys (so they
    # type literally again), clear the label, restore the bar cursor.
    set --local to_insert "enable-search+unbind($modal_keys)+change-border-label()+execute-silent(_fzf_vi_cursor insert)"

    # 1) Initialize: at startup unbind all modal keys (begin in INSERT mode,
    #    typing filters like default fzf) and set the bar cursor.
    echo "--bind=start:unbind($modal_keys)+execute-silent(_fzf_vi_cursor insert)"

    # 2) ESC is the mode switch / second-escape-to-close:
    #    - If search is NOT already disabled (INSERT mode, whether FZF_INPUT_STATE
    #      is "enabled" or "hidden"), enter NORMAL mode: disable the search input,
    #      rebind the modal keys, show the label, switch to a block cursor.
    #      The trailing backward-char puts the block ON the last char (vim's
    #      end-of-line), instead of past it where INSERT mode leaves the caret.
    #      Note: fzf does not expose the query cursor column, so the block can
    #      still drift past the last char via `l` overshoot or right after a
    #      delete; fully preventing that would require tracking the column
    #      ourselves and spawning a process on every h/l/x/s (rejected to keep
    #      every key instant).
    #    - Otherwise we are already in NORMAL mode, so ESC aborts (closes) fzf.
    #    The command runs under fish, so use fish syntax (and/or), not POSIX.
    echo "--bind=esc:transform:test \"\$FZF_INPUT_STATE\" != disabled; and echo \"disable-search+rebind($modal_keys)+backward-char+change-border-label(NORMAL)+execute-silent(_fzf_vi_cursor normal)\"; or echo abort"

    # 3) NORMAL-mode navigation. These take effect only once rebound (after ESC).
    #    They are PURE native fzf actions (no process spawn) so holding a key to
    #    scroll stays instant. h/l move the query cursor left/right (vim-style).
    echo "--bind=j:down"
    echo "--bind=k:up"
    echo "--bind=h:backward-char"
    echo "--bind=l:forward-char"
    echo "--bind=g:first"
    echo "--bind=G:last"
    echo "--bind=q:abort"

    # 4) NORMAL-mode editing of the query line (vim-style):
    #    x  delete the char after the cursor; at end of line act like backspace
    #    s  substitute that char (delete it, then return to INSERT)
    #    dd delete the whole line (clear the query)        -- via _fzf_vi_op
    #    cc change the whole line (clear query, INSERT)     -- via _fzf_vi_op
    #
    # fzf does not expose the query cursor column, so we cannot branch on
    # "cursor at end of line". Instead, `forward-char+backward-delete-char` is
    # correct in BOTH cases without a branch: mid-line, forward-char steps over
    # the next char and backward-delete-char removes it (== delete the char after
    # the cursor); at end of line, forward-char is a no-op and backward-delete-char
    # removes the preceding char (== backspace). Both are pure native actions, so
    # no process is spawned.
    set --local del_forward 'forward-char+backward-delete-char'
    echo "--bind=x:$del_forward"
    echo "--bind=s:$del_forward+$to_insert"
    echo "--bind=d:transform:_fzf_vi_op d $sid"
    echo "--bind=c:transform:_fzf_vi_op c $sid"

    # 5) Return to INSERT mode and let the user type a query again.
    #    i inserts before the cursor (caret unchanged); a appends after it
    #    (forward-char first, matching vim); / also returns to INSERT.
    echo "--bind=i:$to_insert"
    echo "--bind=a:forward-char+$to_insert"
    echo "--bind=/:$to_insert"
end
