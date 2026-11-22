use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
skip_all 'Cairo backend requires Linux runtime libraries' unless $^O eq 'linux' && eval { require Uji::Draw::GTK4; 1 };
use Uji::Draw;
use MIME::Base64 qw[encode_base64];
use File::Temp   qw[tempfile];
subtest 'the Cairo backend implements the portable drawing contract' => sub {
    my $context = Uji::Draw::GTK4::measurement_context();
    isa_ok Uji::Draw::GTK4->new( cr => $context, w => 4, h => 4 ), ['Uji::Draw'], 'backend inherits the portable draw class';
    for my $name (
        qw[
        clear line rect fill_rect ellipse fill_ellipse arc fill_pie
        polyline polygon fill_polygon rounded_rect fill_rounded_rect
        text measure_text image image_size fill_linear_gradient
        save restore translate rotate scale
        ]
    ) {
        can_ok 'Uji::Draw::GTK4', $name;
    }
    Uji::Draw::GTK4::release_measurement_context($context);
};
subtest 'the Cairo backend paints every primitive without error' => sub {
    my $context = Uji::Draw::GTK4::measurement_context();
    my $d       = Uji::Draw::GTK4->new( cr => $context, w => 240, h => 160 );
    my @log;

    # Generate a real PNG fixture with Cairo itself; no repository binary needed.
    my ( $fh, $png_path ) = tempfile( SUFFIX => '.png', UNLINK => 0 );
    close $fh;
    my $surface = Uji::Draw::GTK4::cairo_image_surface_create( 0, 2, 2 );
    is Uji::Draw::GTK4::cairo_surface_write_to_png( $surface, $png_path ), 0, 'fixture PNG written';
    Uji::Draw::GTK4::cairo_surface_destroy($surface);
    open my $png_fh, '<:raw', $png_path or die "cannot read $png_path: $!";
    local $/;
    my $png = <$png_fh>;
    close $png_fh;
    unlink $png_path;
    my $uri   = 'data:image/png;base64,' . encode_base64( $png, '' );
    my $error = eval {
        $d->clear('#101820');
        $d->color('#FF0000');
        $d->width(2);
        $d->line( 0, 0, 239, 159 );
        $d->polyline( [ 10, 10 ], [ 30, 40 ], [ 60, 15 ] );
        $d->polygon( [ 80, 10 ], [ 110, 10 ], [ 95, 45 ] );
        $d->fill_polygon( [ 120, 10 ], [ 150, 10 ], [ 135, 45 ] );
        $d->rect( 10, 60, 40, 30 );
        $d->fill_rect( 60, 60, 40, 30 );
        $d->ellipse( 110, 60, 40, 30 );
        $d->fill_ellipse( 160, 60, 40, 30 );
        $d->arc( 10, 100, 40, 40, 0, 180 );
        $d->fill_pie( 60, 100, 40, 40, 0, 120 );
        $d->rounded_rect( 110, 100, 40, 40, 8 );
        $d->fill_rounded_rect( 160, 100, 40, 40, 8 );
        $d->fill_linear_gradient( 10, 145, 190, 10, '#0000FF', '#00FF00', 0 );
        $d->save;
        $d->translate( 5, 5 );
        $d->rotate(15);
        $d->scale( 1.1, 1.1 );
        $d->fill_rect( 0, 0, 10, 10 );
        $d->restore;
        push @log, [ 'measure', $d->measure_text( 'Hello Uji', size => 14, bold => 1 ) ];
        $d->text( 'Hello Uji', 10, 30, size => 14, color => '#FFFFFF', bold => 1, underline => 1 );
        push @log, [ 'missing',  $d->image_size('/no/such-image.png') ];
        push @log, [ 'data_uri', $d->image_size($uri) ];
        $d->image( $uri, 200, 130, 20, 20 );
        $d->alpha(128);
        $d->fill_rect( 200, 10, 20, 20 );
        $d->alpha(255);
        $d->antialias(0);
        $d->antialias(1);
        1;
    };
    ok $error, 'on_draw completed every primitive' or diag $@;
    my ($measure) = grep { $_->[0] eq 'measure' } @log;
    ok $measure && $measure->[1] > 0 && $measure->[2] > 0, 'measure_text returned positive dimensions';
    my ($missing) = grep { $_->[0] eq 'missing' } @log;
    is $missing && [ @$missing[ 1, 2 ] ], [ 0, 0 ], 'missing image reports 0x0';
    my ($data_uri) = grep { $_->[0] eq 'data_uri' } @log;
    is $data_uri && [ @$data_uri[ 1, 2 ] ], [ 2, 2 ], 'PNG data URI measured from a temp file';
    Uji::Draw::GTK4::release_measurement_context($context);
};
done_testing;
