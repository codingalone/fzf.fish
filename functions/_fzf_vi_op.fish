function _fzf_vi_op --description "fzf vi-mode operator-pending state machine for two-key commands (dd, cc)."
    # fzf has no native multi-key chords, so we emulate vim's operator-pending
    # state. This function is bound to the operator key (d or c) via `transform`,
    # so its stdout is interpreted by fzf as actions.
    #
    # Args: $argv[1] = operator char (d|c); $argv[2] = session id (the launching
    # shell's PID, baked into the binding so the marker path is stable across
    # keypresses within one fzf session yet unique per shell).
    #
    # We use a short TIME WINDOW (like vim's timeoutlen) instead of clearing the
    # pending state on every other keypress. That matters for performance: it
    # keeps the navigation keys (j/k/h/l/...) as pure native fzf actions with NO
    # process spawn, so only the operator keys themselves ever start a shell.
    # A second press of the same operator within the window completes the
    # command; otherwise it just (re)arms the timer.
    set --local op $argv[1]
    set --local marker /tmp/fzf_vi_op.$argv[2]
    set --local window 1 # seconds

    set --local now (date +%s)
    set --local prev_op
    set --local prev_t 0
    test -e $marker; and read --local prev_op prev_t <$marker

    if test "$prev_op" = "$op"; and test (math "$now - $prev_t") -le $window
        # Second press within the window: complete the operator, disarm.
        command rm -f $marker
        switch $op
            case d # dd: delete the whole query line
                echo 'clear-query'
            case c # cc: change the whole line -> clear query and return to INSERT.
                # Keep in sync with $modal_keys / $to_insert in _fzf_vi_mode_bindings.
                echo 'clear-query+enable-search+unbind(j,k,h,l,i,a,/,q,g,G,x,s,d,c)+change-border-label()+execute-silent(_fzf_vi_cursor insert)'
        end
    else
        # First press: arm the timer. Emit nothing (a no-op for fzf).
        printf '%s %s\n' $op $now >$marker
    end
end
