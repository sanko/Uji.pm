use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Affix qw[:core :types :memory];
use Uji;
use Uji::Layout;
use Uji::Driver;
skip_all 'GTK4 backend requires Linux runtime libraries' unless $^O eq 'linux';
my $AVAILABLE = eval {
    require Uji::Driver::GTK4;
    1;
};
skip_all "GTK4 backend unavailable: $@" unless $AVAILABLE;
use Acme::Parataxis::Channel;
affix 'libgtk-4.so.1', 'gtk_widget_get_visible',     [ Pointer [Void] ]                         => Int;
affix 'libgtk-4.so.1', 'gtk_widget_activate_action', [ Pointer [Void], String, Pointer [Void] ] => Void;
my $channel = Acme::Parataxis::Channel->new( capacity => 1024 );
my $driver  = Uji::Driver::GTK4->new;
my $READY   = eval { $driver->init($channel); 1 };
skip_all "GTK4 display unavailable: $@" unless $READY;

sub drain_messages {
    my @messages;
    push @messages, $channel->get while $channel->size;
    return @messages;
}

sub pump_events ( $count = 8 ) {
    for ( 1 .. $count ) {
        $driver->poll_events;
        select undef, undef, undef, 0.02;
    }
    drain_messages();
}
my $view = Uji::window(
    id       => 'dlgmenu',
    title    => 'Dialog + menu test',
    w        => 580,
    h        => 440,
    menu_bar => Uji::menu_bar(
        menus => [
            Uji::menu(
                label => 'File',
                items => [
                    Uji::menu_item( label => 'New',  on_click => { type => 'MENU_NEW' } ),
                    Uji::menu_item( label => 'Open', on_click => { type => 'MENU_OPEN' } ),
                    Uji::menu_separator(),
                    Uji::menu_item( label => 'Exit', on_click => { type => 'QUIT' } )
                ]
            ),
            Uji::menu( label => 'Help', items => [ Uji::menu_item( label => 'About', on_click => { type => 'MENU_ABOUT' } ) ] )
        ]
    ),
    child => Uji::column( padding => 12, spacing => 8, children => [ Uji::button( id => 'btn-open', label => 'Open' ), Uji::text('Content') ] )
);
my $layout = Uji::Layout->new( driver => $driver );
$driver->mount($view);
$layout->compute($view);
$driver->mount_children($view);
$layout->compute($view);
pump_events();
subtest 'native dialog methods are available' => sub {
    for my $method (qw[show_message_box show_file_open_dialog show_file_save_dialog]) {
        can_ok $driver, $method;
    }
};
subtest 'scrolled window has no visible scrollbars' => sub {
    my $sw = $driver->_client_widget('dlgmenu');
    ok $sw, 'scrolled window widget exists';
    my $hs = Uji::Driver::GTK4::gtk_scrolled_window_get_hscrollbar($sw);
    my $vs = Uji::Driver::GTK4::gtk_scrolled_window_get_vscrollbar($sw);
    is gtk_widget_get_visible($hs), 0, 'horizontal scrollbar hidden';
    is gtk_widget_get_visible($vs), 0, 'vertical scrollbar hidden';
};
subtest 'native menu bar is mounted' => sub {
    my $rec = $driver->_get_registry_record('dlgmenu');
    ok $rec->{menu_bar},         'menu bar record exists';
    ok $rec->{menu_bar}{widget}, 'menu bar widget exists';
    is gtk_widget_get_visible( $rec->{menu_bar}{widget} ), 1, 'menu bar is visible';
    ok @{ $rec->{menu_bar}{callbacks} } >= 4, 'action callbacks are registered';
};
subtest 'menu actions dispatch portable messages' => sub {
    my $rec = $driver->_get_registry_record('dlgmenu');
    my $win = $rec->{widget};

    # The first action is "New" (uji.act0). Activate it through the widget's
    # installed action group, exercising the full GMenu -> GAction -> channel path.
    gtk_widget_activate_action( $win, 'uji.act0', undef );
    my @messages = drain_messages();
    ok scalar(@messages) >= 1, 'at least one message was queued';
    is $messages[0]{type}, 'MENU_NEW', 'menu action dispatched the expected message';
};
my $win = $driver->_get_registry_record('dlgmenu')->{widget};
Uji::Driver::GTK4::gtk_window_close($win) if $win;
pump_events();
done_testing;
