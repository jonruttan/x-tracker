; # x-tracker -- a music tracker on x-lang
;
; ## tracker/field.x -- the tracker's lines typed: their history's file and kinds
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A line typed at the foot of the screen, a command, a cell, its effects
; or an instrument's text, is x-lib-editor's editor/line Line, and the
; lines typed before are its editor/history History.  What is the
; tracker's own is here: the file they are kept in, how many of each kind,
; and which kind each line is kept under.

(module tracker/field)

(import editor/history History)

; The lines kept of each kind.
(def history-keep 500)

; The file the history is kept in, $XDG_STATE_HOME/x/tracker-history, else
; ~/.local/state/x/tracker-history; nil where there is no home.
(def history-path (fn (_) (History file "tracker")))

; The kind a line's history is kept under: an effect of the song's mix
; with the others of its kind, an F4 prop's value with the props'.
(def history-kind (fn (_ kind) (if (pair? kind) (if (eq? (first kind) (lit prop)) (lit prop) (lit effect)) kind)))

(provide tracker/field history-keep history-path history-kind)
