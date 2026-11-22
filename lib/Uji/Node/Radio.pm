use v5.40;
use experimental 'class';
use Uji::Node;
class Uji::Node::Radio v0.0.1 : isa(Uji::Node) {
    field $value       : param : reader = '';
    field $label       : param : reader = '';
    field $first       : param : reader = 0;       # first member of an exclusive selection group
    field $selected    : param : reader = 0;
    field $on_select   : param : reader = undef;
    field $group_start : param = 0;                # portable constructor alias for `first`
    sub _type {'radio'}
    ADJUST { $first = 1 if $group_start }

    # Platform-neutral alias: describes intent rather than any native style bit.
    method is_group_start () {$first}
};
1;
