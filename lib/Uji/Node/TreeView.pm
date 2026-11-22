use v5.40;
use experimental 'class';
use Uji::Node;
class Uji::Node::TreeView v0.0.1 : isa(Uji::Node) {
    field $value     : param : reader = undef;    # selected node value
    field $nodes     : param : reader = [];       # [ { value => ..., label => ..., children => [...] } ]
    field $expanded  : param : reader = [];       # values of expanded parent nodes
    field $on_select : param : reader = undef;    # sub ($value) { ... }
    field $focused   : param : reader = 0;

    # Portable constructor aliases. They describe the behaviour without naming
    # a native tree control or its item handles.
    field $selected_value  : param = undef;
    field $items           : param = undef;
    field $expanded_values : param = undef;
    field $on_selection    : param = undef;
    ADJUST {
        $value     = $selected_value  if !defined($value) && defined($selected_value);
        $nodes     = $items           if defined $items;
        $expanded  = $expanded_values if defined $expanded_values;
        $on_select = $on_selection    if !defined($on_select) && defined($on_selection);

        # VDOM nodes are snapshots: copy the descriptor tree so an in-place model
        # mutation cannot hide a diff from the reconciler.
        my $clone;
        $clone = sub ($item) {
            return $item unless ref $item;
            return [ map { $clone->($_) } @$item ]                       if ref $item eq 'ARRAY';
            return { map { $_ => $clone->( $item->{$_} ) } keys %$item } if ref $item eq 'HASH';
            return $item;
        };
        $nodes    = $clone->( $nodes    // [] );
        $expanded = $clone->( $expanded // [] );
    }

    method total_node_count () {
        my $count;
        $count = sub ($items) {
            my $n = 0;
            for my $item ( @{ $items // [] } ) {
                $n += 1 + $count->( ref $item eq 'HASH' ? ( $item->{children} // $item->{nodes} // [] ) : [] );
            }
            return $n;
        };
        return $count->($nodes);
    }

    # Platform-neutral readers for the behaviour behind native-flavoured names.
    method selected_value ()  {$value}
    method items ()           {$nodes}
    method expanded_values () {$expanded}
    method on_selection ()    {$on_select}
    sub _type                 {'tree_view'}
};
1;
