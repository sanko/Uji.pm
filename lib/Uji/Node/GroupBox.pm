use v5.40;
use experimental 'class';
use Uji::Node;
class Uji::Node::GroupBox v0.0.1 : isa(Uji::Node) {
    field $label    : param : reader = '';
    field $child    : param : reader = undef;    # legacy single-child form
    field $children : param = undef;             # list form
    field $padding  : param : reader = 12;
    field $spacing  : param : reader = 0;
    sub _type {'group_box'}

    # Accept either `child => $node` (the historical API) or `children => [...]`
    method children () {
        return $children if $children;
        return $child ? [$child] : [];
    }
};
1;
