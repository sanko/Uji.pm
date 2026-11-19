use v5.40;
use FindBin;
use lib "$FindBin::Bin/../lib";
use blib;
use Uji qw[:all];

# A tiny Paint-like drawing app. Everything lives in the model; pointer input
# arrives as ordinary TEA messages and each repaint redraws the whole scene.
my @TOOLS = (
    [ pencil       => 'Pencil' ],
    [ line         => 'Line' ],
    [ rect         => 'Rectangle' ],
    [ fill_rect    => 'Fill Rect' ],
    [ ellipse      => 'Ellipse' ],
    [ fill_ellipse => 'Fill Ellipse' ]
);
my @PALETTE = (
    [ Black  => '#111111' ],
    [ Red    => '#D32F2F' ],
    [ Green  => '#388E3C' ],
    [ Blue   => '#1976D2' ],
    [ Orange => '#F57C00' ],
    [ Purple => '#7B1FA2' ]
);
my @WIDTHS = ( 1, 2, 4, 8 );

# Normalise two corners into (x, y, w, h).
sub box ( $a, $b ) {
    my ( $x1, $y1 ) = @$a;
    my ( $x2, $y2 ) = @$b;
    return ( $x1 < $x2 ? $x1 : $x2, $y1 < $y2 ? $y1 : $y2, abs( $x2 - $x1 ), abs( $y2 - $y1 ) );
}

package main {

    sub init () {
        return ( { tool => 'pencil', color => '#111111', color_name => 'Black', width => 2, strokes => [], current => undef, redraw => 0 }, undef );
    }

    sub update ( $msg, $model ) {
        my $m = { %$model, strokes => [ @{ $model->{strokes} } ], current => $model->{current} ? { %{ $model->{current} } } : undef };
        my $t = $msg->{type} // '';
        if ( $t eq 'TOOL' ) {
            $m->{tool} = $msg->{tool};
        }
        elsif ( $t eq 'COLOR' ) {
            $m->{color}      = $msg->{color};
            $m->{color_name} = $msg->{name};
        }
        elsif ( $t eq 'WIDTH' ) {
            $m->{width} = $msg->{width};
        }
        elsif ( $t eq 'POINTER_DOWN' ) {
            my $tool = $m->{tool};
            ( my $kind = $tool ) =~ s/^fill_//;
            $m->{current} = {
                type   => $kind,
                filled => $tool =~ /^fill_/ ? 1 : 0,
                color  => $m->{color},
                width  => $m->{width},
                at     => [ $msg->{x}, $msg->{y} ],
                to     => [ $msg->{x}, $msg->{y} ],
                points => [ [ $msg->{x}, $msg->{y} ] ]
            };
        }
        elsif ( $t eq 'POINTER_MOVE' ) {
            my $cur = $m->{current} or return ( $m, undef );
            $cur->{to} = [ $msg->{x}, $msg->{y} ];
            if ( $cur->{type} eq 'pencil' ) {
                $cur->{points} = [ @{ $cur->{points} } ];
                push @{ $cur->{points} }, [ $msg->{x}, $msg->{y} ];
            }
        }
        elsif ( $t eq 'POINTER_UP' ) {
            my $cur = $m->{current} or return ( $m, undef );
            $cur->{to} = [ $msg->{x}, $msg->{y} ];
            push @{ $cur->{points} }, [ $msg->{x}, $msg->{y} ] if $cur->{type} eq 'pencil';
            push @{ $m->{strokes} },  $m->{current};
            $m->{current} = undef;
        }
        elsif ( $t eq 'UNDO' ) {
            pop @{ $m->{strokes} };
        }
        elsif ( $t eq 'CLEAR' ) {
            $m->{strokes} = [];
            $m->{current} = undef;
        }
        $m->{redraw}++;
        return ( $m, undef );
    }

    sub view ($model) {
        my $draw_scene = sub ($d) {
            $d->clear('#FFFFFF');

            # Light graph paper so the surface reads as a drawing area.
            my ( $cw, $ch ) = $d->size;
            $d->color('#F0F3F7');
            $d->width(1);
            for ( my $x = 0; $x < $cw; $x += 25 ) { $d->line( $x, 0,  $x,  $ch ) }
            for ( my $y = 0; $y < $ch; $y += 25 ) { $d->line( 0,  $y, $cw, $y ) }
            my @scene = @{ $model->{strokes} };
            push @scene, $model->{current} if $model->{current};

            for my $s (@scene) {
                $d->color( $s->{color} );
                $d->width( $s->{width} );
                if ( $s->{type} eq 'pencil' ) {
                    my $pts = $s->{points};
                    if ( @$pts == 1 ) {
                        $d->fill_ellipse( $pts->[0][0] - $s->{width}, $pts->[0][1] - $s->{width}, 2 * $s->{width}, 2 * $s->{width} );
                    }
                    else {
                        $d->polyline($pts);
                    }
                    next;
                }
                if ( $s->{type} eq 'line' ) {
                    $d->line( @{ $s->{at} }, @{ $s->{to} } );
                    next;
                }
                my ( $x, $y, $w, $h ) = box( $s->{at}, $s->{to} );
                if ( $s->{type} eq 'rect' ) {
                    $s->{filled} ? $d->fill_rect( $x, $y, $w, $h ) : $d->rect( $x, $y, $w, $h );
                }
                elsif ( $s->{type} eq 'ellipse' ) {
                    $s->{filled} ? $d->fill_ellipse( $x, $y, $w, $h ) : $d->ellipse( $x, $y, $w, $h );
                }
            }
        };
        my @tool_buttons = map {
            my ( $name, $label ) = @$_;
            button( label => ( $name eq $model->{tool} ? "[$label]" : $label ), on_click => { type => 'TOOL', tool => $name } )
        } @TOOLS;
        my @color_buttons = map {
            my ( $name, $hex ) = @$_;
            button( label => ( $hex eq $model->{color} ? "\x{25CF} $name" : $name ), on_click => { type => 'COLOR', color => $hex, name => $name } )
        } @PALETTE;
        my @width_buttons
            = map { button( label => ( $_ == $model->{width} ? "[$_]" : "$_" ), on_click => { type => 'WIDTH', width => $_ } ) } @WIDTHS;
        my $n      = scalar @{ $model->{strokes} };
        my $status = sprintf 'Tool: %s  |  Colour: %s  |  Width: %dpx  |  Strokes: %d  — drag on the canvas to draw', $model->{tool},
            $model->{color_name}, $model->{width}, $n;
        window(
            title    => 'Uji Paint',
            w        => 780,
            h        => 600,
            centered => 1,
            child    => column(
                padding  => 10,
                spacing  => 8,
                children => [
                    row( spacing => 4, children => \@tool_buttons ),
                    row( spacing => 4, children => \@color_buttons ),
                    row(
                        spacing  => 4,
                        children => [
                            text('Width:'), @width_buttons, text('   '),
                            button( label => 'Undo',  on_click => { type => 'UNDO' } ),
                            button( label => 'Clear', on_click => { type => 'CLEAR' } )
                        ]
                    ),
                    canvas(
                        w               => 720,
                        h               => 430,
                        flex            => 1,
                        background      => '#FFFFFF',
                        redraw          => $model->{redraw},
                        on_draw         => $draw_scene,
                        on_pointer_down => sub ( $x, $y, $buttons ) {
                            return $buttons & 1 ? { type => 'POINTER_DOWN', x => $x, y => $y } : undef;
                        },
                        on_pointer_move => sub ( $x, $y, $buttons ) {
                            return $buttons & 1 ? { type => 'POINTER_MOVE', x => $x, y => $y } : undef;
                        },
                        on_pointer_up => sub ( $x, $y, $buttons ) {
                            return { type => 'POINTER_UP', x => $x, y => $y };
                        }
                    ),
                    status_text($status)
                ]
            )
        );
    }
    Uji::app( init => \&init, update => \&update, view => \&view )->run();
}
