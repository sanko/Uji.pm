use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Draw;
use Uji::Driver;

# ── 1. Portable drawing vocabulary (headless) ───────────────────────────
subtest 'Uji::Draw exposes a complete platform-neutral vocabulary' => sub {
    my @primitives = qw[
        clear line rect fill_rect ellipse fill_ellipse arc fill_pie
        polyline polygon fill_polygon rounded_rect fill_rounded_rect
        text measure_text image image_size fill_linear_gradient
        save restore translate rotate scale
    ];
    for my $name (@primitives) {
        ok Uji::Draw->can($name), "base draw exposes $name";
        my $under = "_$name";
        ok Uji::Draw->can($under), "backend contract defines $under";
    }
    my $d = Uji::Draw->new( w => 40, h => 20 );
    is [ $d->size ],             [ 40, 20 ], 'size reports the box';
    is $d->alpha(100),           100,        'alpha setter returns the value';
    is $d->alpha,                100,        'alpha getter';
    is $d->_argb('#123456'),     0x64123456, 'current alpha is applied to colours';
    is $d->_argb( '#F00', 255 ), 0xFFFF0000, 'explicit alpha wins';
    is $d->alpha(300),           255,        'alpha clamps high';
    is $d->alpha(-1),            0,          'alpha clamps low';
    $d->alpha(255);
    is $d->_argb('#ABCDEF'),                  0xFFABCDEF, 'short/long hex parsing with opaque alpha';
    is $d->_points( [ [ 1, 2 ], [ 3, 4 ] ] ), [ 1, 2, 3, 4 ], 'point pairs are flattened';
    is $d->_points( 1, 2, 3, 4 ),             [ 1, 2, 3, 4 ], 'flat point list passes through';
    like dies( sub { $d->polygon( [ 1, 2 ] ) } ), qr/must implement _polygon/, 'abstract backend dies with a clear message';
};

# ── 2. Driver factory / Cocoa loader ────────────────────────────────────
subtest 'the driver factory maps platforms to the shipped modules' => sub {
    is Uji::Driver::driver_for('MSWin32'), 'Uji::Driver::Win32', 'Windows maps to Win32';
    is Uji::Driver::driver_for('darwin'),  'Uji::Driver::Cocoa', 'macOS maps to Cocoa (not macOS)';
    is Uji::Driver::driver_for('linux'),   'Uji::Driver::GTK4',  'Linux maps to GTK4';
    is Uji::Driver::driver_for('plan9'),   'Uji::Driver::GTK4',  'unknown platforms fall back to GTK4';
    my $file = Uji::Driver::driver_for('darwin');
    $file =~ s{::}{/}g;
    ok eval { require "$file.pm"; 1 },         'the Cocoa driver file can be loaded';
    ok Uji::Driver::Cocoa->isa('Uji::Driver'), 'Cocoa driver inherits the base class';
};

# ── 3. Win32 backend smoke test (exercises every GDI+ call) ──────────────
subtest 'the Win32 draw backend paints every primitive without error' => sub {
    skip_all 'Win32 only' unless $^O eq 'MSWin32';
    use Uji::Driver::Win32;
    use Acme::Parataxis::Channel;
    use MIME::Base64 qw[encode_base64];

    # A tiny 2x2 24-bit BMP, wrapped as a data URI (no external fixture needed).
    my $pixels = "\xFF\x00\x00" x 2 . "\0" x 2;
    $pixels .= $pixels;
    my $bmp      = 'BM' . pack( 'VvvV', 14 + 40 + 16, 0, 0, 54 ) . pack( 'VllvvVVllVV', 40, 2, 2, 1, 24, 0, 16, 0, 0, 0, 0 ) . $pixels;
    my $data_uri = 'data:image/bmp;base64,' . encode_base64( $bmp, '' );
    my @log;
    my $chan = Acme::Parataxis::Channel->new( capacity => 1024 );
    my $drv  = Uji::Driver::Win32->new;
    $drv->init($chan);
    my $canvas = Uji::canvas(
        id      => 'draw-smoke',
        w       => 240,
        h       => 160,
        on_draw => sub ($d) {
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
            my ( $tw, $th ) = $d->measure_text( 'Hello Uji', size => 14, bold => 1 );
            push @log, [ 'measure', $tw, $th ];
            $d->text( 'Hello Uji', 10, 30, size => 14, color => '#FFFFFF', bold => 1 );
            $d->image( 'no-such-image.png', 5, 5 );
            my ( $iw, $ih ) = $d->image_size('no-such-image.png');
            push @log, [ 'image_size', $iw, $ih ];
            my ( $dw, $dh ) = $d->image_size($data_uri);
            push @log, [ 'data_uri_size', $dw, $dh ];
            $d->image( $data_uri, 200, 130, 20, 20 );
            $d->alpha(128);
            $d->fill_rect( 200, 10, 20, 20 );
            $d->alpha(255);
            push @log, ['painted'];
        }
    );
    my $win = Uji::window( id => 'draw-win', title => 'draw', w => 280, h => 200, child => Uji::column( padding => 8, children => [$canvas] ) );
    $drv->mount($win);
    my $layout = Uji::Layout->new( driver => $drv );
    $layout->compute( $win, 0, 0, 280, 200 );
    $drv->mount_children($win);
    $chan->get() while $chan->size;
    my $rec = $drv->_get_registry_record('draw-smoke');
    ok $rec->{hwnd}, 'canvas mounted';
    @log = ();
    Uji::Driver::Win32::InvalidateRect( $rec->{hwnd}, undef, 0 );
    Uji::Driver::Win32::UpdateWindow( $rec->{hwnd} );
    ok grep( { $_->[0] eq 'painted' } @log ), 'on_draw completed all primitives';
    my ($measure) = grep { $_->[0] eq 'measure' } @log;
    ok $measure && $measure->[1] > 0 && $measure->[2] > 0, 'measure_text returned positive dimensions';
    my ($img) = grep { $_->[0] eq 'image_size' } @log;
    is $img && [ $img->[1], $img->[2] ], [ 0, 0 ], 'missing image reports 0x0';
    my ($uri) = grep { $_->[0] eq 'data_uri_size' } @log;
    is $uri && [ $uri->[1], $uri->[2] ], [ 2, 2 ], 'data URI image measured from a temp file';
    Uji::Driver::Win32::SendMessageW( $drv->_get_registry_record('draw-win')->{hwnd}, 0x0010, 0, 0 );    # WM_CLOSE
};
done_testing;
