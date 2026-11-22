use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Layout;
use Uji::Reconciler;
use Uji::Driver;
use Acme::Parataxis::Channel;
skip_all 'GTK4 backend requires Linux runtime libraries' unless $^O eq 'linux';
my $AVAILABLE = eval {
    require Uji::Driver::GTK4;
    require Uji::Draw::GTK4;
    require Acme::Parataxis::Channel;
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

sub pump_events ( $count = 20 ) {
    for ( 1 .. $count ) {
        $driver->poll_events;
        select undef, undef, undef, 0.05;
    }
    drain_messages();
}
my $captured_draw;
my $view = sub ( $label = 'Press', $redraw = 0 ) {
    Uji::window(
        id    => 'gtk-win',
        title => 'GTK4 test',
        w     => 320,
        h     => 220,
        child => Uji::column(
            id       => 'gtk-column',
            padding  => 8,
            children => [
                Uji::text( 'Hello', id => 'gtk-text' ),
                Uji::button( id => 'gtk-button', label => $label, on_click => { type => 'PRESS' } ),
                Uji::canvas(
                    id         => 'gtk-canvas',
                    w          => 200,
                    h          => 100,
                    background => '#FFFFFF',
                    redraw     => $redraw,
                    on_draw    => sub ($d) {
                        $captured_draw = $d;
                        $d->color('#FF0000');
                        $d->line( 0, 0, 50, 50 );
                        $d->text( 'drawn', 5, 5, size => 12, color => '#000000' );
                    },
                    on_pointer_down => sub ( $x, $y, $buttons ) {
                        { type => 'DOWN', x => $x, y => $y, buttons => $buttons };
                    },
                    on_pointer_move => sub ( $x, $y, $buttons ) {
                        $buttons ? { type => 'MOVE', x => $x, y => $y } : undef;
                    },
                    on_pointer_up => sub ( $x, $y, $buttons ) {
                        { type => 'UP', x => $x, y => $y };
                    }
                )
            ]
        )
    );
};
subtest 'the GTK4 driver advertises its implemented slice' => sub {
    my @enabled = qw[
        windows text_measure canvas pointer_events context_menus native_menus
        native_dialogs native_scrollbars virtual_rows cell_editing
        row_checkboxes column_reorder gridlines tree_view
    ];
    is [ sort grep { $driver->supports($_) } @{ Uji::Driver::known_capabilities() } ], [ sort @enabled ], 'only implemented capabilities are enabled';
    for my $name (qw[image status_bar toolbar]) {
        ok !$driver->supports($name), "$name remains reserved";
    }
    my ( $tw, $th ) = $driver->measure_text('Uji');
    ok $tw > 0 && $th > 0, 'text measurement returns positive dimensions';
};
subtest 'windows grow to fit overflowing content and honour constraints' => sub {
    my $tall = sub ( $max_h = 0 ) {
        Uji::window(
            id    => 'gtk-tall',
            w     => 200,
            h     => 100,
            max_h => $max_h,
            child => Uji::column( children => [ map { Uji::text( 'row ' . $_ ) } 1 .. 12 ] )
        );
    };
    my ( $w, $h ) = $driver->_requested_size( $tall->() );
    cmp_ok $h, '>',  100, 'an overflowing column grows the window height';
    cmp_ok $w, '>=', 200, 'the explicit width is respected';
    my ( undef, $capped_h ) = $driver->_requested_size( $tall->(150) );
    is $capped_h, 150, 'max_h clamps the grown height';
};
my $vtree  = $view->();
my $layout = Uji::Layout->new( driver => $driver );
$driver->mount($vtree);
ok $driver->_is_mounted, 'mount creates a live surface';
$layout->compute( $vtree, 0, 0, 320, 220 );
$driver->mount_children($vtree);
$driver->poll_events;
drain_messages();
subtest 'mount registers windows, layout containers, and supported widgets' => sub {
    for my $id (qw[gtk-win gtk-column gtk-text gtk-button gtk-canvas]) {
        my $record = $driver->_get_registry_record($id);
        ok $record, "$id has a registry record";
    }
    my $button = $driver->_get_registry_record('gtk-button');
    is Uji::Driver::GTK4::gtk_button_get_label( $button->{widget} ), 'Press', 'button label reached GTK';
};
subtest 'canvas painting receives a portable draw object' => sub {
    $captured_draw = undef;
    my $cr = Uji::Draw::GTK4::measurement_context();
    $driver->_paint_canvas( 'gtk-canvas', 160, 90, $cr );
    Uji::Draw::GTK4::release_measurement_context($cr);
    isa_ok $captured_draw, ['Uji::Draw'], 'on_draw receives Uji::Draw';
    is [ $captured_draw->size ], [ 160, 90 ], 'draw object is sized to the canvas';
};
subtest 'GTK signals and canvas pointers are routed as portable messages' => sub {
    drain_messages();
    my $button = $driver->_get_registry_record('gtk-button');
    Uji::Driver::GTK4::gtk_widget_activate( $button->{widget} );

    # GTK may deliver the activated signal on a later main-loop iteration.
    for ( 1 .. 5 ) {
        $driver->poll_events;
        select undef, undef, undef, 0.02;
    }
    my @messages = drain_messages();
    ok grep( { $_->{type} eq 'PRESS' } @messages ), 'button clicked signal enqueues on_click';
    $driver->_dispatch_pointer( 'gtk-canvas', 'down', 10, 20, 1 );
    $driver->_dispatch_pointer( 'gtk-canvas', 'move', 15, 25, 1 );
    $driver->_dispatch_pointer( 'gtk-canvas', 'move', 99, 99, 0 );
    $driver->_dispatch_pointer( 'gtk-canvas', 'up',   30, 40, 0 );
    is [ map { $_->{type} } drain_messages() ], [qw[DOWN MOVE UP]], 'pointer callbacks emit DOWN, MOVE, and UP in order';
};
subtest 'absolute layout coordinates reach GtkFixed' => sub {
    pump_events();
    my @text   = $driver->_widget_position('gtk-text');
    my @button = $driver->_widget_position('gtk-button');
    my @canvas = $driver->_widget_position('gtk-canvas');
    cmp_ok $button[1], '>', $text[1],   'button is placed below the text';
    cmp_ok $canvas[1], '>', $button[1], 'canvas is placed below the button';
};
subtest 'reconciliation keeps native widgets and applies property changes' => sub {
    my $canvas_widget = $driver->_get_registry_record('gtk-canvas')->{widget};
    my $button_widget = $driver->_get_registry_record('gtk-button')->{widget};
    my $next          = $view->( 'Again', 1 );
    $layout->compute( $next, 0, 0, 320, 220 );
    Uji::Reconciler->new->patch_windows( [$vtree], [$next], $driver );
    $driver->poll_events;
    drain_messages();
    my $canvas = $driver->_get_registry_record('gtk-canvas');
    is $canvas->{widget},                                       $canvas_widget, 'canvas widget survived the patch';
    is $canvas->{node}->redraw,                                 1,              'redraw prop reached the node';
    is Uji::Driver::GTK4::gtk_button_get_label($button_widget), 'Again',        'button label was updated';
    $vtree = $next;
};
subtest 'close requests can be vetoed and then cleanly allow a QUIT' => sub {
    my $window_widget = $driver->_get_registry_record('gtk-win')->{widget};
    $driver->set_close_request_handler( sub {0} );
    Uji::Driver::GTK4::gtk_window_close($window_widget);
    $driver->poll_events;
    ok $driver->_is_mounted, 'a false close handler vetoes the close';
    $driver->set_close_request_handler( sub {1} );
    Uji::Driver::GTK4::gtk_window_close($window_widget);
    $driver->poll_events for 1 .. 3;
    ok !$driver->_is_mounted,                             'an allowed close removes the surface';
    ok grep( { $_->{type} eq 'QUIT' } drain_messages() ), 'last surface enqueues QUIT';
};
done_testing;
