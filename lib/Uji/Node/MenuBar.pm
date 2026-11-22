use v5.40;
use experimental 'class';
use Uji::Node;
class Uji::Node::MenuBar v0.0.1 : isa(Uji::Node) {
    field $items    : param : reader = undef;    # descriptor tree: [{ label, id, children, ... }]
    field $menus    : param : reader = undef;    # legacy Menu/MenuItem nodes
    field $on_click : param : reader = undef;
    ADJUST {
        $items = _clone_items( $items // _legacy_items( $menus // [] ) );
    }

    # Convert the class-based menu nodes used by older code into descriptor hashes
    sub _legacy_items ($list) {
        my @out;
        for my $node (@$list) {
            next unless $node;
            my $type = $node->can('type') ? $node->type : '';
            if ( $type eq 'menu_separator' ) {
                push @out, { separator => 1 };
                next;
            }
            if ( $type eq 'menu' ) {
                push @out, { label => $node->label // '', children => _legacy_items( $node->items // [] ) };
                next;
            }
            if ( $type eq 'menu_item' ) {
                push @out,
                    {
                    label    => $node->label // '',
                    id       => $node->id,
                    checked  => ( $node->can('checked') ? $node->checked : 0 ),
                    shortcut => $node->shortcut,
                    on_click => $node->on_click
                    };
                next;
            }
            push @out, $node if ref $node eq 'HASH';
        }
        return \@out;
    }

    sub _clone_items ($list) {
        return [ map { _clone_item($_) } @$list ];
    }

    sub _clone_item ($it) {
        return { separator => 1 } if $it->{separator};

        # Keep scalars, callbacks AND message-descriptor hashes (on_click => { type => ... }),
        # which are the common way editor_menu.pl-style items dispatch actions. Only drop
        # objects/arrayrefs other than children, which are never meaningful menu props.
        my %c = map { $_ => $it->{$_} } grep { !ref $it->{$_} || ref $it->{$_} eq 'CODE' || ref $it->{$_} eq 'HASH' } keys %$it;
        $c{children} = _clone_items( $it->{children} ) if $it->{children};
        return \%c;
    }
    sub _type {'menu_bar'}
};
1;
