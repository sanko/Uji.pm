use v5.40;
use lib 'lib';
use blib;
use Uji qw[:all];
use utf8;

# Two independent top-level windows driven by ONE shared model state:
# - The Controller window allows adding log lines and toggling a background ping flag.
# - The Viewer window renders the growing log in real-time.
# Closing either window updates state; closing the final window exits the process.
my $init = sub () {
    return ( { log => [], pinging => 0 }, undef );
};
my $update = sub ( $msg, $model ) {
    my $m = { %$model, log => [ @{ $model->{log} } ] };
    my $t = $msg->{type};
    if ( $t eq 'ADD_LINE' ) {
        push @{ $m->{log} }, "Log entry #" . ( @{ $m->{log} } + 1 ) . " recorded.";
    }
    elsif ( $t eq 'CLEAR' ) {
        $m->{log} = [];
    }
    elsif ( $t eq 'TOGGLE_PING' ) {
        $m->{pinging} = $m->{pinging} ? 0 : 1;
    }
    return ( $m, undef );
};
my $view = sub ($model) {

    # Window 1: The Viewer
    my $viewer = window(
        id       => 'viewer_win',
        title    => 'Uji Multi-Window: Log Viewer',
        w        => 380,
        h        => 320,
        centered => 0,
        child    => column(
            padding  => 10,
            spacing  => 8,
            children => [
                text( "Viewer active — " . @{ $model->{log} } . " total lines" ),

                #scroll_view(
                #   column(
                #       spacing  => 4,
                #       padding  => 4,
                #      children => [ map { text($_) } @{ $model->{log} } ]
                #  ),
                #   flex => 1
                #)
            ]
        )
    );

    # Window 2: The Controller
    my $controller = window(
        id       => 'ctrl_win',
        title    => 'Uji Multi-Window: Controller',
        w        => 300,
        h        => 200,
        centered => 1,
        child    => column(
            padding  => 14,
            spacing  => 10,
            children => [
                text( 'Background Ping: ' . ( $model->{pinging} ? 'ACTIVE' : 'IDLE' ) ),
                button( label => 'Add a log line', on_click => { type => 'ADD_LINE' } ),
                button( label => 'Toggle Ping',    on_click => { type => 'TOGGLE_PING' } ),
                button( label => 'Clear log',      on_click => { type => 'CLEAR' } )
            ]
        )
    );

    # Returning an arrayref mounts multiple top-level windows simultaneously
    return [ $controller, $viewer ];
};
app( init => $init, update => $update, view => $view )->run();
