use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Layout;
use Uji::Driver;
use Acme::Parataxis::Channel;
skip_all 'GTK4 backend requires Linux runtime libraries' unless $^O eq 'linux';
my $AVAILABLE = eval {
    require Uji::Driver::GTK4;
    1;
};
skip_all "GTK4 backend unavailable: $@" unless $AVAILABLE;
my $channel = Acme::Parataxis::Channel->new( capacity => 1024 );
my $driver  = Uji::Driver::GTK4->new;
my $READY   = eval { $driver->init($channel); 1 };
skip_all "GTK4 display unavailable: $@" unless $READY;

sub drain_messages {
    my @messages;
    push @messages, $channel->get while $channel->size;
    return @messages;
}

sub pump_events ( $count = 6 ) {
    for ( 1 .. $count ) {
        $driver->poll_events;
        select undef, undef, undef, 0.02;
    }
    drain_messages();
}
my $view = Uji::window(
    id    => 'sw',
    title => 'Structural widget test',
    w     => 480,
    h     => 720,
    child => Uji::column(
        padding  => 8,
        spacing  => 6,
        children => [
            Uji::progress_bar( id => 'pb',         value         => 25, flex => 1 ),
            Uji::progress_bar( id => 'pb-marquee', indeterminate => 1,  flex => 1 ),
            Uji::group_box( id => 'gb', label => 'Settings', child => Uji::checkbox( id => 'gb-child', label => 'Nested', checked => 0 ) ),
            Uji::combo_box(
                id       => 'cbx',
                editable => 0,
                options  => [ { value => 'a', label => 'Alpha' }, { value => 'b', label => 'Beta' }, { value => 'c', label => 'Cherry' } ],
                value    => 'a'
            ),
            Uji::scroll_view( id => 'sv', flex => 1, child => Uji::text( 'scrolled content', id => 'sv-child' ) ),
            Uji::split_view(
                id        => 'sp',
                flex      => 1,
                split     => 0.4,
                on_change => sub ($ratio) { { type => 'SET_SPLIT', val => $ratio } },
                first     => Uji::text( 'left',  id => 'sp-first' ),
                second    => Uji::text( 'right', id => 'sp-second' )
            ),
            Uji::tab_panel(
                id       => 'tp',
                selected => 0,
                tabs     => [
                    Uji::tab( label => 'One', child => Uji::text( 'tab one', id => 'tp-one' ) ),
                    Uji::tab( label => 'Two', child => Uji::text( 'tab two', id => 'tp-two' ) )
                ]
            ),
            Uji::tree_view(
                id        => 'tv',
                flex      => 1,
                value     => 'b',
                expanded  => ['a'],
                on_select => sub ($v) { { type => 'TREE_SELECT', val => $v } },
                nodes     => [
                    { value => 'a', label => 'Alpha', children => [ { value => 'a1', label => 'A-one' } ] },
                    { value => 'b', label => 'Bravo', children => [ { value => 'b1', label => 'B-one' } ] }
                ]
            )
        ]
    )
);
my $layout = Uji::Layout->new( driver => $driver );
$driver->mount($view);
$layout->compute($view);
$driver->mount_children($view);
$layout->compute($view);
pump_events();
sub rec_of ($id) { $driver->_get_registry_record($id) }
subtest 'structural widgets have native backing controls' => sub {
    my %expected = (
        pb  => 'progress_bar',
        gb  => 'group_box',
        cbx => 'combo_box',
        sv  => 'scroll_view',
        sp  => 'split_view',
        tp  => 'tab_panel',
        tv  => 'tree_view'
    );
    for my $id ( sort keys %expected ) {
        my $rec = rec_of($id);
        ok $rec,                   "$id has a registry record";
        ok $rec && $rec->{widget}, "$id has a native widget";
        is $rec->{kind}, $expected{$id}, "$id has the expected driver kind";
    }
    for my $id (qw[gb-child sv-child sp-first sp-second tp-one]) {
        ok rec_of($id) && rec_of($id)->{widget}, "$id descendant was mounted";
    }
};
subtest 'progress, combo, group and tree props reach native controls' => sub {
    my $pb = rec_of('pb');
    is Uji::Driver::GTK4::gtk_progress_bar_get_fraction( $pb->{widget} ), 0.25, 'initial progress value reached GtkProgressBar';
    my $patched_pb = Uji::progress_bar( id => 'pb', value => 75 );
    $driver->update_registry($patched_pb);
    $driver->set_prop( 'pb', 'value', 75 );
    is Uji::Driver::GTK4::gtk_progress_bar_get_fraction( $pb->{widget} ), 0.75, 'progress value patch reached GtkProgressBar';
    my $cbx = rec_of('cbx');
    is Uji::Driver::GTK4::gtk_combo_box_get_active( $cbx->{widget} ), 0, 'combo applies its initial model value at mount';
    $driver->set_prop( 'cbx', 'value', 'b' );
    is Uji::Driver::GTK4::gtk_combo_box_get_active( $cbx->{widget} ), 1, 'combo value selects the matching option';
    $driver->set_prop( 'cbx', 'value', 'c' );
    is Uji::Driver::GTK4::gtk_combo_box_get_active( $cbx->{widget} ), 2, 'combo can select its last option (Cherry regression)';
    my $new_options = Uji::combo_box( id => 'cbx', editable => 0, options => [ 'One', 'Two', 'Three' ], value => 'Three' );
    $driver->update_registry($new_options);
    $driver->set_prop( 'cbx', 'options', $new_options->options );
    $driver->set_prop( 'cbx', 'value',   'Three' );
    pump_events(2);
    is Uji::Driver::GTK4::gtk_combo_box_get_active( $cbx->{widget} ), 2, 'replaced combo options accept an index value';
    my $tv = rec_of('tv');
    ok $tv->{store},                   'tree_view has a GtkTreeStore';
    ok $tv->{selection},               'tree_view has a GtkTreeSelection';
    ok exists $tv->{path_by_value}{a}, 'populate built value-to-path map before registration';
    $driver->set_prop( 'tv', 'value', 'a1' );
    pump_events(2);

    # Firing the GtkTreeSelection 'changed' callback exercises the
    # GtkTreeModel ** out-parameter marshalling that used to die on a scalar ref.
    my $changed_cb = $tv->{callbacks}[0];
    my $ok         = eval { $changed_cb->( $tv->{selection}, undef ); 1 };
    ok $ok, 'tree selection changed callback accepts its native signature' or diag $@;
};
subtest 'indeterminate progress bars pulse from the driver timer' => sub {
    my $pb = rec_of('pb-marquee');
    ok $pb->{node}->indeterminate, 'marquee bar is in indeterminate mode';
    my $before = $driver->pulse_count;
    pump_events(12);
    my $after = $driver->pulse_count;
    cmp_ok $after, '>', $before, 'driver timer pulses indeterminate bars while the main context is pumped';
};
subtest 'tab strip is limited to its reserved 32px band' => sub {
    my $tp   = rec_of('tp');
    my $node = $tp->{node};
    $driver->move_widget( 'tp', $node->bx, $node->by, $node->bw, $node->bh );
    my ( $w, $h ) = ( 0, 0 );
    Uji::Driver::GTK4::gtk_widget_get_size_request( $tp->{widget}, \$w, \$h );
    is $h, 32, 'tab strip never consumes the panel body height';
    my $body = rec_of('tp-one');
    ok $body->{widget}, 'active tab body remains mounted';
};
subtest 'split and scroll adjustments are wired' => sub {
    my $sp = rec_of('sp');
    ok $sp->{widget},               'split_view has a draggable handle widget';
    ok defined $sp->{node}->bar_bx, 'splitter geometry was computed';
    my $sv = rec_of('sv');
    ok $sv->{hadj}, 'horizontal scroll adjustment exists';
    ok $sv->{vadj}, 'vertical scroll adjustment exists';

    # Give the inner fixed a scrollable area so the adjustment has a real upper
    # bound; the tiny text child alone would clamp every scroll request to zero.
    Uji::Driver::GTK4::gtk_widget_set_size_request( $sv->{inner_fixed}, 800, 800 );
    pump_events(2);
    $driver->set_prop( 'sv', 'scroll_y', 12 );
    pump_events(2);
    is int Uji::Driver::GTK4::gtk_adjustment_get_value( $sv->{vadj} ), 12, 'scroll_y patch reaches the native adjustment';
};
subtest 'splitter drag follows cumulative cursor offsets' => sub {
    my $sp = rec_of('sp');
    my ( $begin, $update, $end ) = @{ $sp->{callbacks} };
    $begin->( undef, 0, 0, undef );
    drain_messages();
    $update->( undef, 20, 0, undef );
    my @first = drain_messages();
    is scalar @first,   1,           'drag-update dispatches one split change';
    is $first[0]{type}, 'SET_SPLIT', 'on_change action is preserved';
    my $r1 = $first[0]{val};
    $update->( undef, 10, 0, undef );
    my @second = drain_messages();
    my $r2     = $second[0]{val};
    cmp_ok $r2, '<', $r1, 'smaller cumulative offset moves the splitter back toward the start';
    $update->( undef, 40, 0, undef );
    my @third = drain_messages();
    my $r3    = $third[0]{val};
    cmp_ok $r3, '>',  $r1, 'larger cumulative offset moves the splitter toward the cursor';
    cmp_ok $r3, '<=', 1,   'splitter ratio stays clamped';
    $end->( undef, 0, 0, undef );
    ok !exists $sp->{drag_start}, 'drag-end clears the captured start position';
};
my $win = rec_of('sw')->{widget};
Uji::Driver::GTK4::gtk_window_close($win) if $win;
pump_events(2);
done_testing;
