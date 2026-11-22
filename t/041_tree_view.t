use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Layout;
use Uji::Reconciler;
use MockDriver;

sub props_named ( $calls, $name ) {
    return grep { $_->[2] eq $name } @$calls;
}
subtest 'tree view accepts portable aliases and snapshots its descriptor tree' => sub {
    my $cb   = sub { { type => 'SELECT' } };
    my $tree = Uji::tree_view(
        selected_value  => 'a1',
        items           => [ { value => 'a', label => 'Alpha', children => [ { value => 'a1', label => 'A-one' } ] } ],
        expanded_values => ['a'],
        on_selection    => $cb
    );
    is $tree->type,              'tree_view',     'factory creates a tree_view node';
    is $tree->value,             'a1',            'selected_value sets the original value field';
    is $tree->nodes->[0]{label}, 'Alpha',         'items sets the original nodes field';
    is $tree->expanded->[0],     'a',             'expanded_values sets the original expanded field';
    is $tree->on_select,         $cb,             'on_selection sets the original callback';
    is $tree->selected_value,    'a1',            'selected_value reader reflects the value';
    is $tree->items,             $tree->nodes,    'items reader returns the nodes';
    is $tree->expanded_values,   $tree->expanded, 'expanded_values reader returns expanded';
    is $tree->on_selection,      $cb,             'on_selection reader returns the callback';
    is $tree->total_node_count,  2,               'total_node_count walks nested children';
    my $model = [ { value => 'a', label => 'Alpha', children => [ { value => 'a1', label => 'A-one' } ] } ];
    my $snap  = Uji::tree_view( nodes => $model );
    $model->[0]{label} = 'Changed';
    $model->[0]{children}[0]{value} = 'changed';
    is $snap->nodes->[0]{label},              'Alpha', 'top-level node mutation cannot change the snapshot';
    is $snap->nodes->[0]{children}[0]{value}, 'a1',    'nested node mutation cannot change the snapshot';
};
subtest 'layout gives tree views an indented content-based intrinsic size' => sub {
    my $drv    = MockDriver->new;
    my $layout = Uji::Layout->new( driver => $drv );
    my $tree   = Uji::tree_view(
        nodes => [ { value => 'a', label => 'Alpha', children => [ { value => 'a1', label => 'A-one' } ] }, { value => 'b', label => 'Bravo' } ] );
    my ( $w, $h ) = $layout->_intrinsic($tree);
    cmp_ok $w, '>=', 240, 'intrinsic width has a usable minimum';
    cmp_ok $w, '>',  200, 'indentation and labels influence the width';
    cmp_ok $h, '>=', 220, 'intrinsic height has a usable minimum';
    my $sized = Uji::tree_view( nodes => [], h => 300 );
    is [ $layout->_intrinsic($sized) ], [ 240, 300 ], 'explicit height is respected for an empty tree';
};
subtest 'reconciler diffs tree hierarchy, expansion, and selection separately' => sub {
    my $drv        = MockDriver->new;
    my $reconciler = Uji::Reconciler->new;
    my $build      = sub ( $nodes, $expanded, $value ) {
        Uji::tree_view( nodes => $nodes, expanded => $expanded, value => $value );
    };
    my @nodes = ( { value => 'a', label => 'Alpha', children => [ { value => 'a1', label => 'A-one' } ] } );
    my $old   = $build->( \@nodes, [], 'a' );
    my $win   = Uji::window( child => $old );
    $drv->mount($win);
    $drv->mount_children($win);
    my $selection = $build->( \@nodes, [], 'a1' );
    $reconciler->patch( $old, $selection, $drv, $win->id );
    is [ map { $_->[2] } props_named( $drv->calls, 'value' ) ], ['value'], 'selection-only change sends value';
    is scalar props_named( $drv->calls, 'nodes' ),    0, 'selection-only change does not resend nodes';
    is scalar props_named( $drv->calls, 'expanded' ), 0, 'selection-only change does not resend expansion';
    my $expanded = $build->( \@nodes, ['a'], 'a1' );
    $reconciler->patch( $selection, $expanded, $drv, $win->id );
    is scalar props_named( $drv->calls, 'expanded' ), 1, 'expansion change sends expanded';
    is scalar props_named( $drv->calls, 'nodes' ),    0, 'expansion change does not resend nodes';
    $nodes[0]{label} = 'In-place edit';
    my $edited = $build->( \@nodes, ['a'], 'a1' );
    $reconciler->patch( $expanded, $edited, $drv, $win->id );
    is scalar props_named( $drv->calls, 'nodes' ), 1, 'in-place node mutation is still detected';
};
done_testing;
