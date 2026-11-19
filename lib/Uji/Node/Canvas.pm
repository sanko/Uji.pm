use v5.40;
use experimental 'class';
use Uji::Node;
class Uji::Node::Canvas v0.0.1 : isa(Uji::Node) {
    field $on_draw : param : reader = undef;    # sub ($draw) { ... }
    field $redraw  : param : reader = 0;        # bump counter to trigger repaints

    # Pointer events use surface-local coordinates and a button mask (1 = primary,
    # 2 = secondary). Callbacks may return a message for the TEA channel.
    field $on_pointer_down : param : reader = undef;    # sub ($x, $y, $buttons)
    field $on_pointer_move : param : reader = undef;    # sub ($x, $y, $buttons)
    field $on_pointer_up   : param : reader = undef;    # sub ($x, $y, $buttons)
    sub _type {'canvas'}
};
1;
